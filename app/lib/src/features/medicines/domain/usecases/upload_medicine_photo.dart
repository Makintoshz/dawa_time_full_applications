import 'dart:typed_data';

import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/medicine.dart';
import '../repositories/medicines_repository.dart';

typedef UploadMedicinePhotoParams = ({String medicineId, Uint8List jpeg});

class UploadMedicinePhoto
    implements UseCase<Medicine, UploadMedicinePhotoParams> {
  const UploadMedicinePhoto(this._repository);

  final MedicinesRepository _repository;

  @override
  Future<Result<Medicine>> call(UploadMedicinePhotoParams params) =>
      _repository.uploadPhoto(params.medicineId, params.jpeg);
}
