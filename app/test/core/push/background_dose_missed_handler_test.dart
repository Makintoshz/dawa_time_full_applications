import 'package:app/src/core/push/background_sync_handler.dart';
import 'package:app/src/features/escalation/data/services/local_missed_dose_notifications.dart';
import 'package:app/src/features/escalation/data/services/missed_dose_texts.dart';
import 'package:app/src/features/escalation/domain/entities/dose_missed_signal.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/escalation_fakes.dart';

void main() {
  late List<String> calls;
  late List<DoseMissedSignal> shown;

  setUp(() {
    calls = [];
    shown = [];
  });

  Future<void> handle(
    Map<String, dynamic> data, {
    bool android = true,
    bool follower = true,
    Future<void> Function(DoseMissedSignal)? show,
  }) => handleBackgroundDoseMissedMessage(
    data,
    configure: () async => calls.add('configure'),
    isAndroid: () => android,
    isFollower: () async => follower,
    show: show ?? (signal) async => shown.add(signal),
  );

  const data = {
    'type': 'dose_missed',
    'profile_id': '01PROFILE',
    'event_id': '01EVENT',
  };

  test('Android follower: configure, then one notification', () async {
    await handle(data);

    expect(calls, ['configure']);
    expect(shown, [
      const DoseMissedSignal(profileId: '01PROFILE', eventId: '01EVENT'),
    ]);
  });

  test('the shown notification carries only the generic text', () async {
    final plugin = FakeLocalNotificationsPlugin();
    final notifications = LocalMissedDoseNotifications(
      plugin: plugin,
      texts: LocalizedMissedDoseTexts(locale: const Locale('ar')),
    );

    await handle(data, show: notifications.show);

    expect(plugin.shown, hasLength(1));
    expect(
      plugin.shown.single.body,
      'فيه جرعة ما تأكدت. افتح التطبيق للتفاصيل.',
    );
    expect(plugin.shown.single.payload, '01PROFILE');
  });

  test('a parent-mode device ignores it', () async {
    await handle(data, follower: false);

    expect(shown, isEmpty);
  });

  test(
    'iOS shows no local notification: the server alert is shown by iOS',
    () async {
      await handle(data, android: false);

      expect(calls, isEmpty);
      expect(shown, isEmpty);
    },
  );

  test('malformed or other signals do nothing', () async {
    await handle({'type': 'dose_missed'});
    await handle({'type': 'sync', 'profile_id': '01P', 'v': '2'});

    expect(calls, isEmpty);
    expect(shown, isEmpty);
  });

  test('errors are caught', () async {
    await handleBackgroundDoseMissedMessage(
      data,
      configure: () async => throw Exception('no firebase'),
      isAndroid: () => true,
      isFollower: () async => true,
      show: (_) async => shown.add(const DoseMissedSignal(profileId: 'x')),
    );
    await handle(data, show: (_) async => throw StateError('boom'));

    expect(shown, isEmpty);
  });
}
