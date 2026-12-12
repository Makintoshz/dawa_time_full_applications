import 'dart:collection';
import 'dart:typed_data';

import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/medicine.dart';
import '../../domain/entities/medicine_draft.dart';
import '../../domain/repositories/medicines_repository.dart';
import '../datasources/medicines_remote_datasource.dart';

final class MedicinesRepositoryImpl implements MedicinesRepository {
  MedicinesRepositoryImpl(this._remote);

  static const int photoCacheSize = 32;

  final MedicinesRemoteDataSource _remote;
  final LinkedHashMap<String, Uint8List> _photos =
      LinkedHashMap<String, Uint8List>();

  @override
  Future<Result<List<Medicine>>> getMedicines(String profileId) =>
      _guard(() => _remote.fetchMedicines(profileId));

  @override
  Future<Result<Medicine>> createMedicine(MedicineDraft draft) =>
      _guard(() => _remote.createMedicine(draft));

  @override
  Future<Result<Medicine>> updateMedicine(MedicineDraft draft) =>
      _guard(() => _remote.updateMedicine(draft));

  @override
  Future<Result<Medicine>> uploadPhoto(String medicineId, Uint8List jpeg) =>
      _guard(() async {
        final medicine = await _remote.uploadPhoto(medicineId, jpeg);
        final photoId = medicine.photoId;
        if (photoId != null) _remember(photoId, jpeg);
        return medicine;
      });

  @override
  Future<Result<Medicine>> setPaused(
    String medicineId, {
    required bool paused,
  }) => _guard(
    () => paused
        ? _remote.pauseMedicine(medicineId)
        : _remote.resumeMedicine(medicineId),
  );

  @override
  Future<Result<void>> deleteMedicine(String medicineId) =>
      _guard(() => _remote.deleteMedicine(medicineId));

  @override
  Future<Result<Uint8List>> getPhoto(String medicineId, String photoId) =>
      _guard(() async {
        final cached = _photos.remove(photoId);
        if (cached != null) {
          _photos[photoId] = cached;
          return cached;
        }
        final bytes = await _remote.fetchPhoto(medicineId);
        _remember(photoId, bytes);
        return bytes;
      });

  @override
  Future<Result<Uint8List>> getCurrentPhoto(String medicineId) =>
      _guard(() => _remote.fetchPhoto(medicineId));

  void _remember(String photoId, Uint8List bytes) {
    _photos.remove(photoId);
    _photos[photoId] = bytes;
    while (_photos.length > photoCacheSize) {
      _photos.remove(_photos.keys.first);
    }
  }

  static Future<Result<T>> _guard<T>(Future<T> Function() call) async {
    try {
      return Ok(await call());
    } catch (e) {
      return Err(exceptionToFailure(e));
    }
  }
}
