import '../../../../core/alarm/alarm_permission.dart';
import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';

class RequestAlarmPermission implements UseCase<void, AlarmPermission> {
  const RequestAlarmPermission(this._service);

  final AlarmPermissionService _service;

  @override
  Future<Result<void>> call(AlarmPermission permission) async {
    await _service.request(permission);
    return const Ok(null);
  }
}
