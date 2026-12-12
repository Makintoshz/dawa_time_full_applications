import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/device_repository.dart';

class ResetOnFreshInstall implements UseCase<bool, NoParams> {
  const ResetOnFreshInstall(this._repository);

  final DeviceRepository _repository;

  @override
  Future<Result<bool>> call(NoParams params) =>
      _repository.resetIfFreshInstall();
}
