import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/alarm_repository.dart';

class StopRing implements UseCase<void, String> {
  const StopRing(this._repository);

  final AlarmRepository _repository;

  @override
  Future<Result<void>> call(String platformId) =>
      _repository.stopRing(platformId);
}
