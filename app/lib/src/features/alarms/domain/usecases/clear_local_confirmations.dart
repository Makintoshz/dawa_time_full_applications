import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/alarm_repository.dart';

class ClearLocalConfirmations implements UseCase<void, NoParams> {
  const ClearLocalConfirmations(this._repository);

  final AlarmRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) =>
      _repository.clearConfirmations();
}
