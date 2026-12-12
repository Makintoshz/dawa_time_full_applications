import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/medicine.dart';
import '../repositories/medicines_repository.dart';

class GetMedicines implements UseCase<List<Medicine>, String> {
  const GetMedicines(this._repository);

  final MedicinesRepository _repository;

  @override
  Future<Result<List<Medicine>>> call(String profileId) =>
      _repository.getMedicines(profileId);
}
