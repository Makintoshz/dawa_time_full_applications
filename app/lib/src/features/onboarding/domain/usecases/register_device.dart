import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/device_role.dart';
import '../entities/device_session.dart';
import '../repositories/device_repository.dart';

class RegisterDevice implements UseCase<DeviceSession, DeviceRole> {
  const RegisterDevice(this._repository);

  final DeviceRepository _repository;

  @override
  Future<Result<DeviceSession>> call(DeviceRole role) =>
      _repository.register(role);
}
