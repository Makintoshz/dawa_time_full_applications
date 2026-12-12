enum AlarmPermission { notification, exactAlarm, fullScreen, alarmKit }

abstract interface class AlarmPermissionService {
  Future<List<AlarmPermission>> missing();

  Future<void> request(AlarmPermission permission);
}
