import 'package:app/src/core/alarm/alarm_engine.dart';
import 'package:app/src/core/alarm/alarmkit_alarm_engine.dart';
import 'package:app/src/core/alarm/android_alarm_engine.dart';
import 'package:app/src/core/alarm/notification_alarm_engine.dart';
import 'package:app/src/core/alarm/platform_info.dart';
import 'package:app/src/core/alarm/select_alarm_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses the iOS major version', () {
    expect(PlatformInfo.parseIosMajor('Version 26.0 (Build 23A341)'), 26);
    expect(PlatformInfo.parseIosMajor('Version 18.5 (Build 22F76)'), 18);
    expect(PlatformInfo.parseIosMajor('26.1'), 26);
    expect(PlatformInfo.parseIosMajor('unknown'), isNull);
  });

  test(
    'Android → alarm, iOS 26 → AlarmKit, iOS 18 → notifications, other → none',
    () {
      expect(
        selectAlarmEngine(const PlatformInfo(platform: AppPlatform.android)),
        isA<AndroidAlarmEngine>(),
      );
      expect(
        selectAlarmEngine(
          const PlatformInfo(platform: AppPlatform.ios, iosMajor: 26),
        ),
        isA<AlarmKitAlarmEngine>(),
      );
      expect(
        selectAlarmEngine(
          const PlatformInfo(platform: AppPlatform.ios, iosMajor: 27),
        ),
        isA<AlarmKitAlarmEngine>(),
      );
      expect(
        selectAlarmEngine(
          const PlatformInfo(platform: AppPlatform.ios, iosMajor: 18),
        ),
        isA<NotificationAlarmEngine>(),
      );
      expect(
        selectAlarmEngine(const PlatformInfo(platform: AppPlatform.ios)),
        isA<NotificationAlarmEngine>(),
      );
      final other = selectAlarmEngine(
        const PlatformInfo(platform: AppPlatform.other),
      );
      expect(other, isA<UnsupportedAlarmEngine>());
      expect(other.capacity, 0);
    },
  );

  test('capacities: notifications 60, the others unlimited', () {
    expect(NotificationAlarmEngine(installSound: () async {}).capacity, 60);
    expect(AndroidAlarmEngine().capacity, isNull);
    expect(AlarmKitAlarmEngine().capacity, isNull);
  });

  test('RingRequest equality', () {
    final at = DateTime.utc(2026, 12, 7, 5);
    expect(
      RingRequest(ringId: 1, fireAt: at, title: 't', body: 'b'),
      RingRequest(ringId: 1, fireAt: at, title: 't', body: 'b'),
    );
  });
}
