import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/medicine.dart';
import '../repositories/medicines_repository.dart';

typedef SetMedicinePausedParams = ({String medicineId, bool paused});

class SetMedicinePaused implements UseCase<Medicine, SetMedicinePausedParams> {
  const SetMedicinePaused(this._repository);

  final MedicinesRepository _repository;

  @override
  Future<Result<Medicine>> call(SetMedicinePausedParams params) =>
      _repository.setPaused(params.medicineId, paused: params.paused);
}
