import 'dart:typed_data';

import '../../../../core/result/result.dart';
import '../entities/medicine.dart';
import '../entities/medicine_draft.dart';

abstract interface class MedicinesRepository {
  Future<Result<List<Medicine>>> getMedicines(String profileId);

  Future<Result<Medicine>> createMedicine(MedicineDraft draft);

  Future<Result<Medicine>> updateMedicine(MedicineDraft draft);

  Future<Result<Medicine>> uploadPhoto(String medicineId, Uint8List jpeg);

  Future<Result<Medicine>> setPaused(String medicineId, {required bool paused});

  Future<Result<void>> deleteMedicine(String medicineId);

  Future<Result<Uint8List>> getPhoto(String medicineId, String photoId);

  Future<Result<Uint8List>> getCurrentPhoto(String medicineId);
}
