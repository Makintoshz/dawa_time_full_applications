import '../../../../core/result/result.dart';
import '../entities/device_role.dart';
import '../entities/device_session.dart';

abstract interface class DeviceRepository {
  Future<Result<DeviceSession?>> getSession();

  Future<Result<DeviceSession>> register(DeviceRole role);

  Future<Result<bool>> resetIfFreshInstall();

  Future<Result<void>> uploadPushToken(String pushToken);

  Future<Result<void>> deleteRemote();

  Future<Result<void>> wipeIdentity();
}
