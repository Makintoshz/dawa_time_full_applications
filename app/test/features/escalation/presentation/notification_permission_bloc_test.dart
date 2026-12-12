import 'package:app/src/features/escalation/presentation/bloc/notification_permission_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/escalation_fakes.dart';

void main() {
  late FakeNotificationPermissionSource source;
  late FakeAppSettingsOpener settings;

  setUp(() {
    source = FakeNotificationPermissionSource(granted: false);
    settings = FakeAppSettingsOpener();
  });

  NotificationPermissionBloc build() =>
      NotificationPermissionBloc(source: source, settings: settings);

  const missing = NotificationPermissionState(
    NotificationPermissionStatus.missing,
  );
  const granted = NotificationPermissionState(
    NotificationPermissionStatus.granted,
  );

  test('starts unknown, without a hint', () {
    expect(build().state.showHint, isFalse);
  });

  blocTest<NotificationPermissionBloc, NotificationPermissionState>(
    'a check reports missing (hint) or granted (no hint)',
    build: build,
    act: (bloc) async {
      bloc.add(const NotificationPermissionChecked());
      await Future<void>.delayed(Duration.zero);
      source.granted = true;
      bloc.add(const NotificationPermissionChecked());
    },
    expect: () => [missing, granted],
    verify: (bloc) => expect(bloc.state.showHint, isFalse),
  );

  blocTest<NotificationPermissionBloc, NotificationPermissionState>(
    'a failed read counts as missing and never throws',
    build: () {
      source.throws = true;
      return build();
    },
    act: (bloc) => bloc.add(const NotificationPermissionChecked()),
    expect: () => [missing],
  );

  blocTest<NotificationPermissionBloc, NotificationPermissionState>(
    'the first link asks once, later links do not',
    build: build,
    act: (bloc) async {
      bloc.add(const NotificationPermissionFirstLinked());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const NotificationPermissionFirstLinked());
    },
    expect: () => [granted],
    verify: (_) {
      expect(source.requests, 1);
      expect(source.asked, isTrue);
    },
  );

  blocTest<NotificationPermissionBloc, NotificationPermissionState>(
    'a denied request shows the hint',
    build: () {
      source.grantOnRequest = false;
      return build();
    },
    act: (bloc) => bloc.add(const NotificationPermissionFirstLinked()),
    expect: () => [missing],
    verify: (_) => expect(source.requests, 1),
  );

  blocTest<NotificationPermissionBloc, NotificationPermissionState>(
    'already asked: no prompt, only a recheck',
    build: () {
      source.asked = true;
      return build();
    },
    act: (bloc) => bloc.add(const NotificationPermissionFirstLinked()),
    expect: () => [missing],
    verify: (_) => expect(source.requests, 0),
  );

  blocTest<NotificationPermissionBloc, NotificationPermissionState>(
    'the settings button opens the system settings',
    build: build,
    act: (bloc) => bloc.add(const NotificationPermissionSettingsOpened()),
    expect: () => <NotificationPermissionState>[],
    verify: (_) => expect(settings.opened, 1),
  );
}
