import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/medicine.dart';
import '../entities/medicine_draft.dart';
import '../repositories/medicines_repository.dart';

class SaveMedicine implements UseCase<Medicine, MedicineDraft> {
  const SaveMedicine(this._repository);

  final MedicinesRepository _repository;

  @override
  Future<Result<Medicine>> call(MedicineDraft draft) => draft.isNew
      ? _repository.createMedicine(draft)
      : _repository.updateMedicine(draft);
}
