import 'dart:async';

import 'package:timezone/timezone.dart' as tz;

import '../../../../core/alarm/alarm_engine.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../../../core/utils/logger.dart';
import '../../../sync/domain/entities/parent_snapshot.dart';
import '../../domain/entities/alarm_slot.dart';
import '../../domain/entities/parent_doses.dart';
import '../../domain/entities/scheduled_ring.dart';
import '../../domain/repositories/alarm_repository.dart';
import '../../domain/services/slot_planner.dart';
import '../datasources/alarm_local_datasource.dart';
import '../services/alarm_texts.dart';

typedef LocalSnapshotReader = Future<Result<ParentSnapshot?>> Function();

typedef DeviceZoneReader = Future<String?> Function();

typedef PairedProfileReader = Future<String?> Function();

final class AlarmRepositoryImpl implements AlarmRepository {
  AlarmRepositoryImpl({
    required this._engine,
    required this._local,
    required this._readSnapshot,
    required this._deviceZone,
    required this._pairedProfileId,
    required this._texts,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const Duration firedRetention = Duration(hours: 1);

  final AlarmEngine _engine;
  final AlarmLocalDataSource _local;
  final LocalSnapshotReader _readSnapshot;
  final DeviceZoneReader _deviceZone;
  final PairedProfileReader _pairedProfileId;
  final AlarmTexts _texts;
  final DateTime Function() _clock;
  Future<void> _tail = Future<void>.value();
  Future<void>? _initialized;
  final StreamController<void> _confirmations =
      StreamController<void>.broadcast();

  Future<T> _chain<T>(Future<T> Function() body) {
    final run = _tail.then((_) => body());
    _tail = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<void> _ready() async {
    final pending = _initialized ??= _engine.initialize();
    try {
      await pending;
    } catch (_) {
      if (identical(_initialized, pending)) _initialized = null;
      rethrow;
    }
  }

  @override
  Future<Result<void>> reschedule() => _chain(_reschedule);

  @override
  Future<Result<AlarmSlot?>> slotForRing(String platformId) =>
      _chain(() => _slotForRing(platformId));

  @override
  Future<Result<void>> confirm(AlarmSlot slot, DateTime takenAt) =>
      _chain(() => _confirm(slot, takenAt));

  @override
  Future<Result<void>> cancelAll() => _chain(_cancelAll);

  @override
  Future<Result<void>> clearConfirmations() => _chain(() async {
    try {
      await _local.clearConfirmations();
      _confirmations.add(null);
      return const Ok(null);
    } catch (e) {
      AppLogger.warning('confirmation clear failed', e);
      return Err(exceptionToFailure(e));
    }
  });

  @override
  Stream<void> watchConfirmations() => _confirmations.stream;

  @override
  Future<Result<ParentDoses>> doses() async {
    final now = _clock().toUtc();
    try {
      final read = await _readSnapshot();
      if (read case Err(:final failure)) {
        AppLogger.warning('parent home: local copy unreadable', failure);
        return Err(failure);
      }
      final snapshot = read.dataOrNull;
      final paired = await _pairedProfileId();
      if (snapshot == null || snapshot.profileId != paired) {
        return const Ok(ParentDoses.empty);
      }
      final location = await _location(snapshot);
      return Ok(
        SlotPlanner.home(
          SlotPlanner.slots(snapshot, location, now),
          confirmed: await _local.confirmedKeys(),
          now: now,
          location: location,
          photoPaths: snapshot.photoPaths,
        ),
      );
    } catch (e) {
      AppLogger.warning('parent home read failed', e);
      return Err(exceptionToFailure(e));
    }
  }

  @override
  Future<Result<void>> stopRing(String platformId) async {
    try {
      await _ready();
      await _engine.stopSound(platformId);
      return const Ok(null);
    } catch (e) {
      AppLogger.warning('ring stop failed: $platformId', e);
      return Err(exceptionToFailure(e));
    }
  }

  @override
  Stream<String> watchRings() => _engine.fired;

  @override
  Future<Result<String?>> activeRing() async {
    try {
      await _ready();
      return Ok(await _engine.active());
    } catch (e) {
      AppLogger.warning('active ring lookup failed', e);
      return Err(exceptionToFailure(e));
    }
  }

  Future<tz.Location> _location(ParentSnapshot snapshot) async {
    String? device;
    try {
      device = await _deviceZone();
    } catch (_) {
      device = null;
    }
    final resolved = SlotPlanner.resolveLocation([snapshot.timezone, device]);
    if (resolved.fellBack) {
      AppLogger.info('alarm zone fell back to ${resolved.location.name}');
    }
    return resolved.location;
  }

  Future<Result<void>> _reschedule() async {
    final now = _clock().toUtc();
    try {
      await _ready();
    } catch (e) {
      AppLogger.warning('alarm engine init failed', e);
      return Err(exceptionToFailure(e));
    }
    try {
      await _local.purgeConfirmations(now);
    } catch (e) {
      AppLogger.warning('confirmation purge failed', e);
    }

    final read = await _readSnapshot();
    if (read case Err(:final failure)) {
      AppLogger.warning('reschedule skipped: local copy unreadable', failure);
      return Err(failure);
    }
    final snapshot = read.dataOrNull;

    final String? paired;
    try {
      paired = await _pairedProfileId();
    } catch (e) {
      AppLogger.warning('reschedule skipped: paired id unreadable', e);
      return Err(exceptionToFailure(e));
    }
    if (paired == null || (snapshot != null && snapshot.profileId != paired)) {
      AppLogger.info(
        'reschedule: no matching paired profile, cancelling all rings',
      );
      return _cancelAll();
    }

    try {
      final desired = <int, ScheduledRing>{};
      if (snapshot != null) {
        final location = await _location(snapshot);
        final planned = SlotPlanner.rings(
          SlotPlanner.slots(snapshot, location, now),
          confirmed: await _local.confirmedKeys(),
          now: now,
        );
        final capacity = _engine.capacity;
        final kept = capacity == null || planned.length <= capacity
            ? planned
            : planned.sublist(0, capacity);
        for (final ring in kept) {
          desired[ring.ringId] = ScheduledRing(
            ringId: ring.ringId,
            platformId: '',
            profileId: ring.slot.profileId,
            scheduledAt: ring.slot.scheduledAt,
            ring: ring.ring,
            fireAt: ring.fireAt,
            body: _texts.body(ring.slot),
          );
        }
      }

      final settled = <int>{};
      var cancelled = 0;
      for (final row in await _local.readRings()) {
        if (!row.fireAt.isAfter(now)) {
          if (!row.fireAt.isAfter(now.subtract(firedRetention))) {
            await _local.deleteRing(row.ringId);
          }
          settled.add(row.ringId);
          continue;
        }
        final wanted = desired[row.ringId];
        if (wanted != null &&
            wanted.body == row.body &&
            wanted.profileId == row.profileId) {
          settled.add(row.ringId);
          continue;
        }
        try {
          await _engine.cancel(row.platformId);
          await _local.deleteRing(row.ringId);
          cancelled++;
        } catch (e) {
          AppLogger.warning('ring cancel failed: ${row.ringId}', e);
          settled.add(row.ringId);
        }
      }

      var scheduled = 0;
      final title = desired.isEmpty ? '' : _texts.title;
      for (final ring in desired.values) {
        if (settled.contains(ring.ringId)) continue;
        final String platformId;
        try {
          platformId = await _engine.schedule(
            RingRequest(
              ringId: ring.ringId,
              fireAt: ring.fireAt,
              title: title,
              body: ring.body,
            ),
          );
        } catch (e) {
          AppLogger.warning('ring schedule failed: ${ring.ringId}', e);
          continue;
        }
        try {
          await _local.saveRing(
            ScheduledRing(
              ringId: ring.ringId,
              platformId: platformId,
              profileId: ring.profileId,
              scheduledAt: ring.scheduledAt,
              ring: ring.ring,
              fireAt: ring.fireAt,
              body: ring.body,
            ),
          );
          scheduled++;
        } catch (e) {
          AppLogger.warning('ring row save failed: ${ring.ringId}', e);
          try {
            await _engine.cancel(platformId);
          } catch (e) {
            AppLogger.warning('ring cancel failed: ${ring.ringId}', e);
          }
        }
      }
      AppLogger.info(
        'alarms rescheduled: ${desired.length} wanted, $scheduled new, $cancelled cancelled',
      );
      return const Ok(null);
    } catch (e) {
      AppLogger.warning('reschedule failed', e);
      return Err(exceptionToFailure(e));
    }
  }

  Future<Result<AlarmSlot?>> _slotForRing(String platformId) async {
    try {
      final row = await _local.ringByPlatformId(platformId);
      if (row == null) return const Ok(null);
      final read = await _readSnapshot();
      if (read case Err(:final failure)) return Err(failure);
      final snapshot = read.dataOrNull;
      if (snapshot == null || snapshot.profileId != row.profileId) {
        return const Ok(null);
      }
      final location = await _location(snapshot);
      for (final slot in SlotPlanner.slots(
        snapshot,
        location,
        row.scheduledAt,
      )) {
        if (slot.scheduledAt != row.scheduledAt || slot.medicines.isEmpty) {
          continue;
        }
        return Ok(
          AlarmSlot(
            slot: slot,
            ring: row.ring,
            platformId: platformId,
            photoPaths: snapshot.photoPaths,
          ),
        );
      }
      return const Ok(null);
    } catch (e) {
      AppLogger.warning('ring slot lookup failed: $platformId', e);
      return Err(exceptionToFailure(e));
    }
  }

  Future<Result<void>> _confirm(AlarmSlot slot, DateTime takenAt) async {
    final scheduledAt = slot.slot.scheduledAt;
    Failure? failure;
    try {
      final read = await _readSnapshot();
      final snapshot = read.dataOrNull;
      final location = snapshot == null ? tz.UTC : await _location(snapshot);
      final keepUntil = SlotPlanner.keepUntil(scheduledAt, location);
      await _local.saveConfirmations([
        for (final medicine in slot.medicines)
          (
            medicineId: medicine.id,
            scheduledAt: scheduledAt,
            takenAt: takenAt.toUtc(),
            keepUntil: keepUntil,
          ),
      ]);
    } catch (e) {
      AppLogger.warning('confirmation write failed: ${slot.platformId}', e);
      failure = exceptionToFailure(e);
    }

    if (failure == null) _confirmations.add(null);

    if (!slot.isSilent) {
      try {
        await _ready();
        await _engine.stopSound(slot.platformId);
      } catch (e) {
        AppLogger.warning('ring stop failed: ${slot.platformId}', e);
      }
    }

    final now = _clock().toUtc();
    try {
      for (final row in await _local.readRings()) {
        if (row.scheduledAt != scheduledAt ||
            row.profileId != slot.slot.profileId) {
          continue;
        }
        if (!row.fireAt.isAfter(now)) {
          if (slot.isSilent) {
            try {
              await _ready();
              await _engine.stopSound(row.platformId);
              await _engine.cancel(row.platformId);
            } catch (e) {
              AppLogger.warning('fired ring stop failed: ${row.ringId}', e);
            }
          }
          continue;
        }
        try {
          await _engine.cancel(row.platformId);
          await _local.deleteRing(row.ringId);
        } catch (e) {
          AppLogger.warning('ring cancel failed: ${row.ringId}', e);
        }
      }
    } catch (e) {
      AppLogger.warning('ring lookup failed', e);
    }

    if (failure != null) return Err(failure);
    await _reschedule();
    return const Ok(null);
  }

  Future<Result<void>> _cancelAll() async {
    Object? error;
    try {
      await _ready();
      await _engine.cancelAll();
    } catch (e) {
      AppLogger.warning('alarm cancel-all failed', e);
      error = e;
    }
    try {
      await _local.deleteAllRings();
    } catch (e) {
      AppLogger.warning('ring table clear failed', e);
      error ??= e;
    }
    return error == null ? const Ok(null) : Err(exceptionToFailure(error));
  }
}
