import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/device_role.dart';
import '../../domain/entities/device_session.dart';
import '../../domain/repositories/device_repository.dart';
import '../datasources/device_info_datasource.dart';
import '../datasources/device_local_datasource.dart';
import '../datasources/device_remote_datasource.dart';
import '../models/registration_model.dart';

final class DeviceRepositoryImpl implements DeviceRepository {
  DeviceRepositoryImpl({
    required this._remote,
    required this._local,
    required this._info,
  });

  final DeviceRemoteDataSource _remote;
  final DeviceLocalDataSource _local;
  final DeviceInfoDataSource _info;

  ({DeviceRole role, RegistrationModel registration})? _unsaved;

  @override
  Future<Result<DeviceSession?>> getSession() => _run(_local.readSession);

  @override
  Future<Result<DeviceSession>> register(DeviceRole role) => _run(() async {
    final pending = _unsaved;
    final registration = pending != null && pending.role == role
        ? pending.registration
        : await _remote.register(role, await _info.read());
    _unsaved = (role: role, registration: registration);
    final session = registration.toEntity();
    await _local.saveSession(token: registration.token, session: session);
    _unsaved = null;
    return session;
  });

  @override
  Future<Result<bool>> resetIfFreshInstall() => _run(() async {
    if (await _local.isInstallMarked()) return false;
    await _local.clearSession();
    await _local.markInstalled();
    return true;
  });

  @override
  Future<Result<void>> uploadPushToken(String pushToken) =>
      _run(() => _remote.updatePushToken(pushToken));

  @override
  Future<Result<void>> deleteRemote() => _run(_remote.deleteMe);

  @override
  Future<Result<void>> wipeIdentity() => _run(() async {
    _unsaved = null;
    await _local.wipeIdentity();
  });

  Future<Result<T>> _run<T>(Future<T> Function() action) async {
    try {
      return Ok(await action());
    } catch (e) {
      return Err(exceptionToFailure(e));
    }
  }
}
