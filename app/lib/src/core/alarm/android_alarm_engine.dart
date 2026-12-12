import 'package:alarm/alarm.dart';

import '../utils/logger.dart';
import 'alarm_engine.dart';

class AndroidAlarmPlugin {
  const AndroidAlarmPlugin();

  Future<void> init() => Alarm.init();

  Future<bool> set(AlarmSettings settings) =>
      Alarm.set(alarmSettings: settings);

  Future<bool> stop(int id) => Alarm.stop(id);

  Future<void> stopAll() => Alarm.stopAll();

  Future<void> check() => Alarm.checkAlarm();

  Stream<Set<int>> get ringing =>
      Alarm.ringing.map((set) => {for (final alarm in set.alarms) alarm.id});

  Set<int> get ringingNow => {
    for (final alarm in Alarm.ringing.value.alarms) alarm.id,
  };
}

final class AndroidAlarmEngine implements AlarmEngine {
  AndroidAlarmEngine({this._plugin = const AndroidAlarmPlugin()});

  static const String chimeAsset = 'assets/sounds/alarm_chime.wav';

  final AndroidAlarmPlugin _plugin;

  @override
  int? get capacity => null;

  @override
  Future<void> initialize() => _plugin.init();

  @override
  Future<String> schedule(RingRequest request) async {
    final settings = AlarmSettings(
      id: request.ringId,
      dateTime: request.fireAt.toLocal(),
      assetAudioPath: chimeAsset,
      loopAudio: true,
      vibrate: true,
      volumeSettings: const VolumeSettings.fixed(),
      warningNotificationOnKill: false,
      androidFullScreenIntent: true,
      allowSameSecondScheduling: true,
      notificationSettings: NotificationSettings(
        title: request.title,
        body: request.body,
        androidStopAlarmOnDismiss: false,
      ),
    );
    if (!await _plugin.set(settings)) throw StateError('alarm not set');
    return request.ringId.toString();
  }

  @override
  Future<void> cancel(String platformId) => _stop(platformId);

  @override
  Future<void> cancelAll() => _plugin.stopAll();

  @override
  Future<void> stopSound(String platformId) => _stop(platformId);

  Future<void> _stop(String platformId) async {
    final id = int.tryParse(platformId);
    if (id != null) await _plugin.stop(id);
  }

  @override
  Stream<String> get fired {
    var previous = <int>{};
    return _plugin.ringing.expand((ids) {
      final started = ids.difference(previous);
      previous = ids;
      return [for (final id in started) id.toString()];
    });
  }

  @override
  Future<String?> active() async {
    try {
      await _plugin.check();
    } catch (e) {
      AppLogger.warning('alarm state check failed', e);
    }
    final ids = _plugin.ringingNow;
    return ids.isEmpty ? null : ids.first.toString();
  }
}
