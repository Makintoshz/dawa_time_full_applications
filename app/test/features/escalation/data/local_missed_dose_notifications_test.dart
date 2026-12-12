import 'package:app/src/features/escalation/data/services/local_missed_dose_notifications.dart';
import 'package:app/src/features/escalation/data/services/missed_dose_texts.dart';
import 'package:app/src/features/escalation/domain/entities/dose_missed_signal.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/escalation_fakes.dart';

void main() {
  late FakeLocalNotificationsPlugin plugin;

  setUp(() => plugin = FakeLocalNotificationsPlugin());

  LocalMissedDoseNotifications build([Locale locale = const Locale('ar')]) =>
      LocalMissedDoseNotifications(
        plugin: plugin,
        texts: LocalizedMissedDoseTexts(locale: locale),
      );

  test('one high-importance notification with the generic ARB text and the profile id', () async {
    final notifications = build();
    const signal = DoseMissedSignal(profileId: '01PROFILE', eventId: '01EVENT');

    await notifications.show(signal);

    expect(plugin.initializeCalls, 1);
    expect((plugin.settings!.android!).defaultIcon, '@mipmap/ic_launcher');
    expect(plugin.settings!.iOS!.requestAlertPermission, isFalse);
    expect(plugin.channels, hasLength(1));
    expect(plugin.channels.single.id, 'dose_missed');
    expect(plugin.channels.single.name, 'جرعات ما تأكدت');
    expect(plugin.channels.single.importance, Importance.high);

    final shown = plugin.shown.single;
    expect(shown.body, 'فيه جرعة ما تأكدت. افتح التطبيق للتفاصيل.');
    expect(shown.payload, '01PROFILE');
    expect(shown.id, signal.notificationId);
    final android = shown.details.android!;
    expect(android.channelId, 'dose_missed');
    expect(android.importance, Importance.high);
    expect(android.priority, Priority.high);
  });

  test('English texts follow the locale', () async {
    final notifications = build(const Locale('en'));

    await notifications.show(const DoseMissedSignal(profileId: '01P'));

    expect(
      plugin.shown.single.body,
      'A dose was not confirmed. Open the app for details.',
    );
    expect(plugin.channels.single.name, 'Unconfirmed doses');
  });

  test(
    'initializes once; taps pass the profile id; empty payloads are ignored',
    () async {
      final notifications = build();
      final taps = <String>[];

      await notifications.initialize(onTap: taps.add);
      await notifications.show(const DoseMissedSignal(profileId: '01P'));
      plugin.onTap!('01P');
      plugin.onTap!(null);
      plugin.onTap!('');

      expect(plugin.initializeCalls, 1);
      expect(taps, ['01P']);
    },
  );

  test('the launch payload is answered once', () async {
    final notifications = build();
    plugin.launch = '01P';

    expect(await notifications.launchProfileId(), '01P');
    expect(await notifications.launchProfileId(), isNull);
  });

  test('cancelAll initializes once, then removes every notification', () async {
    final notifications = build();

    await notifications.cancelAll();
    await notifications.cancelAll();

    expect(plugin.initializeCalls, 1);
    expect(plugin.cancelAllCalls, 2);
  });
}
