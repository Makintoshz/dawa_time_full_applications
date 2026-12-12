import 'package:flutter_alarmkit/flutter_alarmkit.dart';

import 'alarm_engine.dart';

class AlarmKitPlugin {
  AlarmKitPlugin([FlutterAlarmkit? kit]) : _kit = kit ?? FlutterAlarmkit();

  final FlutterAlarmkit _kit;

  Future<String> scheduleOneShot({
    required DateTime fireAt,
    required String label,
    required String subtitle,
  }) => _kit.scheduleOneShotAlarm(
    timestamp: fireAt.millisecondsSinceEpoch.toDouble(),
    label: label,
    metadata: AlarmMetadata(icon: 'pills.fill', subtitle: subtitle),
  );

  Future<void> cancel(String id) => _kit.cancelAlarm(alarmId: id);

  Future<void> cancelAll() => _kit.cancelAll();

  Future<void> stop(String id) => _kit.stopAlarm(alarmId: id);

  Future<List<String>> alerting() async => [
    for (final alarm in await _kit.getAlarms())
      if (alarm.state == AlarmState.alerting) alarm.id,
  ];

  Stream<String> get alertingUpdates => _kit
      .alarmUpdates()
      .where((event) => event.alarm?.state == AlarmState.alerting)
      .map((event) => event.alarmId);
}

final class AlarmKitAlarmEngine implements AlarmEngine {
  AlarmKitAlarmEngine({this._plugin});

  AlarmKitPlugin? _plugin;

  AlarmKitPlugin get _kit => _plugin ??= AlarmKitPlugin();

  @override
  int? get capacity => null;

  @override
  Future<void> initialize() async {}

  @override
  Future<String> schedule(RingRequest request) => _kit.scheduleOneShot(
    fireAt: request.fireAt,
    label: request.title,
    subtitle: request.body,
  );

  @override
  Future<void> cancel(String platformId) => _kit.cancel(platformId);

  @override
  Future<void> cancelAll() => _kit.cancelAll();

  @override
  Future<void> stopSound(String platformId) => _kit.stop(platformId);

  @override
  Stream<String> get fired => _kit.alertingUpdates;

  @override
  Future<String?> active() async {
    final ids = await _kit.alerting();
    return ids.isEmpty ? null : ids.first;
  }
}
