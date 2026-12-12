import 'dart:async';

import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../../../core/storage/photo_file_store.dart';
import '../../../../core/utils/logger.dart';
import '../../../onboarding/data/datasources/device_info_datasource.dart';
import '../../domain/entities/parent_snapshot.dart';
import '../../domain/repositories/sync_repository.dart';
import '../datasources/sync_local_datasource.dart';
import '../datasources/sync_remote_datasource.dart';

final class SyncRepositoryImpl implements SyncRepository {
  SyncRepositoryImpl({
    required this._remote,
    required this._local,
    required this._info,
    required this._photos,
    required this._pairedProfileId,
    this._onStored,
  });

  final SyncRemoteDataSource _remote;
  final SyncLocalDataSource _local;
  final DeviceInfoDataSource _info;
  final PhotoFileStore _photos;
  final Future<String?> Function() _pairedProfileId;

  final Future<void> Function()? _onStored;
  Future<void> _tail = Future<void>.value();

  @override
  Future<Result<ParentSnapshot?>> sync() => _chain(_sync);

  @override
  Future<Result<void>> clearLocal() => _chain(_clearLocal);

  Future<T> _chain<T>(Future<T> Function() body) {
    final run = _tail.then((_) => body());
    _tail = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<Result<void>> _clearLocal() async {
    try {
      await _local.clear();
      await _photos.deleteAllExcept(const {});
      return const Ok(null);
    } catch (e) {
      AppLogger.warning('local copy wipe failed', e);
      return Err(exceptionToFailure(e));
    }
  }

  Future<Result<ParentSnapshot?>> _sync() async {
    final bool stored;
    try {
      final timezone = await _readTimezone();
      final snapshot = await _remote.fetchSnapshot(timezone: timezone);
      stored = await _local.replaceUnlessOlder(
        snapshot,
        accept: () => _isPairedWith(snapshot.profileId),
      );
    } catch (e) {
      AppLogger.warning('sync failed', e);
      return Err(exceptionToFailure(e));
    }

    if (stored) await _runOnStored();
    await _acknowledgeStored();
    await _reconcilePhotos();
    return readLocal();
  }

  Future<void> _runOnStored() async {
    final onStored = _onStored;
    if (onStored == null) return;
    try {
      await onStored();
    } catch (e) {
      AppLogger.warning('after-store reschedule failed', e);
    }
  }

  Future<bool> _isPairedWith(String profileId) async {
    try {
      return await _pairedProfileId() == profileId;
    } catch (e) {
      AppLogger.warning('paired profile id unreadable', e);
      return false;
    }
  }

  Future<String?> _readTimezone() async {
    try {
      return (await _info.read()).timezone;
    } catch (_) {
      return null;
    }
  }

  Future<void> _acknowledgeStored() async {
    try {
      final versions = await _local.readVersions();
      if (versions == null) return;
      final acked = versions.ackedVersion;
      if (acked != null && versions.version <= acked) return;
      await _remote.acknowledge(versions.version);
      await _local.saveAckedVersion(versions.version);
    } catch (e) {
      AppLogger.warning('sync ack failed', e);
    }
  }

  Future<void> _reconcilePhotos() async {
    try {
      final stored = await _local.read();
      if (stored == null) return;
      final keep = <String>{};
      for (final medicine in stored.medicines) {
        final photoId = medicine.photoId;
        if (photoId == null || !PhotoFileStore.isValidId(photoId)) continue;
        keep.add(photoId);
        try {
          if (await _photos.pathFor(photoId) != null) continue;
          await _photos.write(
            photoId,
            await _remote.downloadPhoto(medicine.id),
          );
        } catch (e) {
          AppLogger.warning(
            'photo download failed: medicine ${medicine.id}',
            e,
          );
        }
      }
      await _photos.deleteAllExcept(keep);
    } catch (e) {
      AppLogger.warning('photo cleanup failed', e);
    }
  }

  @override
  Future<Result<ParentSnapshot?>> readLocal() async {
    final ParentSnapshot? snapshot;
    try {
      snapshot = await _local.read();
    } catch (e) {
      return Err(exceptionToFailure(e));
    }
    if (snapshot == null) return const Ok(null);
    return Ok(
      snapshot.withPhotoPaths(Map.unmodifiable(await _photoPaths(snapshot))),
    );
  }

  Future<Map<String, String>> _photoPaths(ParentSnapshot snapshot) async {
    final paths = <String, String>{};
    for (final medicine in snapshot.medicines) {
      final photoId = medicine.photoId;
      if (photoId == null || paths.containsKey(photoId)) continue;
      try {
        final path = await _photos.pathFor(photoId);
        if (path != null) paths[photoId] = path;
      } catch (e) {
        AppLogger.warning('photo lookup failed: medicine ${medicine.id}', e);
      }
    }
    return paths;
  }
}
