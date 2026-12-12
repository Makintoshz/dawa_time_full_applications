import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/alarm_repository.dart';

class GetActiveRing implements UseCase<String?, NoParams> {
  const GetActiveRing(this._repository);

  final AlarmRepository _repository;

  @override
  Future<Result<String?>> call(NoParams params) => _repository.activeRing();
}
