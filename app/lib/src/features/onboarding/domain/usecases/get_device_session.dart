import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/device_session.dart';
import '../repositories/device_repository.dart';

class GetDeviceSession implements UseCase<DeviceSession?, NoParams> {
  const GetDeviceSession(this._repository);

  final DeviceRepository _repository;

  @override
  Future<Result<DeviceSession?>> call(NoParams params) =>
      _repository.getSession();
}
