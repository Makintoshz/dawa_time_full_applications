import 'alarm_engine.dart';
import 'alarmkit_alarm_engine.dart';
import 'android_alarm_engine.dart';
import 'notification_alarm_engine.dart';
import 'platform_info.dart';

AlarmEngine selectAlarmEngine(PlatformInfo info) {
  if (info.isAndroid) return AndroidAlarmEngine();
  if (info.hasAlarmKit) return AlarmKitAlarmEngine();
  if (info.isIos) return NotificationAlarmEngine();
  return const UnsupportedAlarmEngine();
}

final class UnsupportedAlarmEngine implements AlarmEngine {
  const UnsupportedAlarmEngine();

  @override
  int? get capacity => 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<String> schedule(RingRequest request) =>
      throw UnsupportedError('no alarm engine');

  @override
  Future<void> cancel(String platformId) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> stopSound(String platformId) async {}

  @override
  Stream<String> get fired => const Stream.empty();

  @override
  Future<String?> active() async => null;
}
