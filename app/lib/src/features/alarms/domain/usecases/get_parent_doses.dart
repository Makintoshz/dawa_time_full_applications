import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/parent_doses.dart';
import '../repositories/alarm_repository.dart';

class GetParentDoses implements UseCase<ParentDoses, NoParams> {
  const GetParentDoses(this._repository);

  final AlarmRepository _repository;

  @override
  Future<Result<ParentDoses>> call(NoParams params) => _repository.doses();
}
