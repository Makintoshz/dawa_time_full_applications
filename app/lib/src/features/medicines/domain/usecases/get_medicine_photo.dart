import 'dart:typed_data';

import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/medicines_repository.dart';

typedef MedicinePhotoParams = ({String medicineId, String photoId});

class GetMedicinePhoto implements UseCase<Uint8List, MedicinePhotoParams> {
  const GetMedicinePhoto(this._repository);

  final MedicinesRepository _repository;

  @override
  Future<Result<Uint8List>> call(MedicinePhotoParams params) =>
      _repository.getPhoto(params.medicineId, params.photoId);
}
