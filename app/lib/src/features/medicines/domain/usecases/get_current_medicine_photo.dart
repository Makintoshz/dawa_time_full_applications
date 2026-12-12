import 'dart:typed_data';

import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/medicines_repository.dart';

class GetCurrentMedicinePhoto implements UseCase<Uint8List, String> {
  const GetCurrentMedicinePhoto(this._repository);

  final MedicinesRepository _repository;

  @override
  Future<Result<Uint8List>> call(String medicineId) =>
      _repository.getCurrentPhoto(medicineId);
}
