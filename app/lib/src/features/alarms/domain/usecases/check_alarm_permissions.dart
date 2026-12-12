import '../../../../core/alarm/alarm_permission.dart';
import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';

class CheckAlarmPermissions
    implements UseCase<List<AlarmPermission>, NoParams> {
  const CheckAlarmPermissions(this._service);

  final AlarmPermissionService _service;

  @override
  Future<Result<List<AlarmPermission>>> call(NoParams params) async =>
      Ok(await _service.missing());
}
