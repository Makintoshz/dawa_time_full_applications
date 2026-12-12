import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:app/src/core/alarm/alarm_engine.dart';
import 'package:app/src/core/alarm/alarmkit_alarm_engine.dart';
import 'package:app/src/core/alarm/android_alarm_engine.dart';
import 'package:app/src/core/alarm/notification_alarm_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAndroidPlugin implements AndroidAlarmPlugin {
  final List<AlarmSettings> saved = [];
  final List<int> stopped = [];
  final StreamController<Set<int>> ringingController =
      StreamController<Set<int>>.broadcast();
  Set<int> now = {};
  bool answer = true;
  int inits = 0;
  int checks = 0;
  bool stoppedAll = false;

  Set<int>? afterCheck;

  @override
  Future<void> init() async => inits++;

  @override
  Future<bool> set(AlarmSettings settings) async {
    saved.add(settings);
    return answer;
  }

  @override
  Future<bool> stop(int id) async {
    stopped.add(id);
    return true;
  }

  @override
  Future<void> stopAll() async => stoppedAll = true;

  @override
  Future<void> check() async {
    checks++;
    final found = afterCheck;
    if (found != null) {
      now = found;
      ringingController.add(found);
    }
  }

  @override
  Stream<Set<int>> get ringing => ringingController.stream;

  @override
  Set<int> get ringingNow => now;
}

class _FakeAlarmKit implements AlarmKitPlugin {
  final List<(DateTime, String, String)> scheduled = [];
  final List<String> calls = [];
  final StreamController<String> updates = StreamController<String>.broadcast();
  List<String> alertingNow = [];

  @override
  Future<String> scheduleOneShot({
    required DateTime fireAt,
    required String label,
    required String subtitle,
  }) async {
    scheduled.add((fireAt, label, subtitle));
    return 'uuid-${scheduled.length}';
  }

  @override
  Future<void> cancel(String id) async => calls.add('cancel:$id');

  @override
  Future<void> cancelAll() async => calls.add('cancelAll');

  @override
  Future<void> stop(String id) async => calls.add('stop:$id');

  @override
  Future<List<String>> alerting() async => alertingNow;

  @override
  Stream<String> get alertingUpdates => updates.stream;
}

class _FakeNotifications implements NotificationPlugin {
  void Function(String?)? onTap;
  final List<
    ({int id, DateTime fireAt, String title, String body, String sound})
  >
  scheduled = [];
  final List<int> cancelled = [];
  String? launch;

  @override
  Future<void> initialize(void Function(String? payload) onTap) async =>
      this.onTap = onTap;

  @override
  Future<void> schedule({
    required int id,
    required DateTime fireAt,
    required String title,
    required String body,
    required String sound,
  }) async => scheduled.add((
    id: id,
    fireAt: fireAt,
    title: title,
    body: body,
    sound: sound,
  ));

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> cancelAll() async {}

  @override
  Future<String?> launchPayload() async => launch;
}

void main() {
  final request = RingRequest(
    ringId: 42,
    fireAt: DateTime.utc(2026, 12, 7, 5),
    title: 'وقت الدواء',
    body: 'دواء الضغط',
  );

  group('Android engine', () {
    test(
      'sets a looping full-screen alarm with the bundled chime at alarm volume',
      () async {
        final plugin = _FakeAndroidPlugin();
        final engine = AndroidAlarmEngine(plugin: plugin);
        await engine.initialize();

        expect(await engine.schedule(request), '42');
        final settings = plugin.saved.single;
        expect(settings.id, 42);
        expect(settings.dateTime.toUtc(), request.fireAt);
        expect(settings.assetAudioPath, 'assets/sounds/alarm_chime.wav');
        expect(settings.loopAudio, isTrue);
        expect(settings.vibrate, isTrue);
        expect(settings.androidFullScreenIntent, isTrue);
        expect(settings.allowSameSecondScheduling, isTrue);
        expect(settings.warningNotificationOnKill, isFalse);
        expect(settings.volumeSettings.volume, isNull);
        expect(settings.notificationSettings.title, 'وقت الدواء');
        expect(settings.notificationSettings.body, 'دواء الضغط');
        expect(
          settings.notificationSettings.androidStopAlarmOnDismiss,
          isFalse,
        );
        expect(plugin.inits, 1);
      },
    );

    test('a refused set throws; cancel and stop use Alarm.stop', () async {
      final plugin = _FakeAndroidPlugin()..answer = false;
      final engine = AndroidAlarmEngine(plugin: plugin);
      await expectLater(engine.schedule(request), throwsStateError);
      await engine.cancel('7');
      await engine.stopSound('8');
      await engine.cancel('not-a-number');
      await engine.cancelAll();
      expect(plugin.stopped, [7, 8]);
      expect(plugin.stoppedAll, isTrue);
    });

    test('fired emits each id once when it starts ringing; active is the ringing id', () async {
      final plugin = _FakeAndroidPlugin();
      final engine = AndroidAlarmEngine(plugin: plugin);
      final fired = <String>[];
      final sub = engine.fired.listen(fired.add);
      plugin.ringingController
        ..add({1})
        ..add({1, 2})
        ..add({2})
        ..add({});
      await pumpEventQueue();
      expect(fired, ['1', '2']);
      await sub.cancel();

      expect(await engine.active(), isNull);
      plugin.now = {5};
      expect(await engine.active(), '5');
    });

    test('active re-checks native state first, so a ring missed by a stale callback is found', () async {
      final plugin = _FakeAndroidPlugin();
      final engine = AndroidAlarmEngine(plugin: plugin);
      final fired = <String>[];
      final sub = engine.fired.listen(fired.add);

      plugin.afterCheck = {9};
      expect(await engine.active(), '9');
      await pumpEventQueue();
      expect(plugin.checks, 1);
      expect(fired, ['9']);
      await sub.cancel();
    });
  });

  group('AlarmKit engine', () {
    test(
      'one-shot alarm with the system sound; the platform id is the UUID',
      () async {
        final kit = _FakeAlarmKit();
        final engine = AlarmKitAlarmEngine(plugin: kit);
        expect(await engine.schedule(request), 'uuid-1');
        expect(kit.scheduled.single, (
          request.fireAt,
          'وقت الدواء',
          'دواء الضغط',
        ));
        await engine.cancel('uuid-1');
        await engine.stopSound('uuid-2');
        await engine.cancelAll();
        expect(kit.calls, ['cancel:uuid-1', 'stop:uuid-2', 'cancelAll']);
      },
    );

    test('fired and active report alerting alarms', () async {
      final kit = _FakeAlarmKit();
      final engine = AlarmKitAlarmEngine(plugin: kit);
      final fired = <String>[];
      final sub = engine.fired.listen(fired.add);
      kit.updates.add('uuid-9');
      await pumpEventQueue();
      expect(fired, ['uuid-9']);
      await sub.cancel();
      expect(await engine.active(), isNull);
      kit.alertingNow = ['uuid-3'];
      expect(await engine.active(), 'uuid-3');
    });
  });

  group('notification engine', () {
    test('installs the chime, schedules a notification with the ring id as payload id', () async {
      final notifications = _FakeNotifications();
      var installs = 0;
      final engine = NotificationAlarmEngine(
        plugin: notifications,
        installSound: () async => installs++,
      );
      await engine.initialize();
      expect(installs, 1);

      expect(await engine.schedule(request), '42');
      final scheduled = notifications.scheduled.single;
      expect(scheduled.id, 42);
      expect(scheduled.fireAt, request.fireAt);
      expect(scheduled.sound, 'alarm_chime_ios.wav');
      await engine.cancel('42');
      expect(notifications.cancelled, [42]);
    });

    test('a failed chime install still initializes', () async {
      final notifications = _FakeNotifications();
      final engine = NotificationAlarmEngine(
        plugin: notifications,
        installSound: () async => throw StateError('io'),
      );
      await engine.initialize();
      expect(notifications.onTap, isNotNull);
    });

    test(
      'a tap fires its payload; the launch payload is answered once',
      () async {
        final notifications = _FakeNotifications()..launch = '42';
        final engine = NotificationAlarmEngine(
          plugin: notifications,
          installSound: () async {},
        );
        await engine.initialize();
        final fired = <String>[];
        final sub = engine.fired.listen(fired.add);
        notifications.onTap!('43');
        notifications.onTap!(null);
        await pumpEventQueue();
        expect(fired, ['43']);
        await sub.cancel();

        expect(await engine.active(), '42');
        expect(await engine.active(), isNull);
      },
    );
  });
}
