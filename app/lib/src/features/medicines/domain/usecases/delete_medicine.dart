import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/medicines_repository.dart';

class DeleteMedicine implements UseCase<void, String> {
  const DeleteMedicine(this._repository);

  final MedicinesRepository _repository;

  @override
  Future<Result<void>> call(String medicineId) =>
      _repository.deleteMedicine(medicineId);
}
