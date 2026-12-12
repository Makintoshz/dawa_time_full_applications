import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/escalation/domain/entities/dose_missed_signal.dart';
import 'package:app/src/features/escalation/presentation/services/missed_dose_coordinator.dart';
import 'package:app/src/features/pairing/domain/entities/parent_profile_summary.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/escalation_fakes.dart';
import '../../../helpers/mocks.dart';

final class _RecordingNavigator implements MissedDoseNavigator {
  final List<String> calls = [];

  @override
  void showParentsList() => calls.add('list');

  @override
  void showParentDetail(ParentProfileSummary parent) =>
      calls.add('detail:${parent.id}');
}

void main() {
  late FakeMissedDoseNotifications notifications;
  late FakePushMessageSource messages;
  late MockGetLinkedParents getLinkedParents;
  late _RecordingNavigator navigator;
  late bool follower;

  setUpAll(() => registerFallbackValue(const NoParams()));

  setUp(() {
    notifications = FakeMissedDoseNotifications();
    messages = FakePushMessageSource();
    getLinkedParents = MockGetLinkedParents();
    navigator = _RecordingNavigator();
    follower = true;
    when(() => getLinkedParents(any()))
        .thenAnswer((_) async => const Ok([tParentA, tParentB]));
  });

  MissedDoseCoordinator build({bool android = true}) => MissedDoseCoordinator(
    notifications: notifications,
    messages: messages,
    getLinkedParents: getLinkedParents,
    isFollower: () => follower,
    isAndroid: android,
    navigator: navigator,
  );

  Map<String, dynamic> missed(String profileId) => {
    'type': 'dose_missed',
    'profile_id': profileId,
    'event_id': '01E',
  };

  test('a tap on a known parent opens its detail over the list', () async {
    await build().start();

    notifications.onTap!(tParentA.id);
    await pumpEventQueue();

    expect(navigator.calls, ['list', 'detail:${tParentA.id}']);
  });

  test('an unknown profile or a failed load opens the list', () async {
    final coordinator = build();
    await coordinator.start();

    await coordinator.open('01JUNKNOWN');
    when(() => getLinkedParents(any()))
        .thenAnswer((_) async => const Err(NetworkFailure()));
    await coordinator.open(tParentA.id);

    expect(navigator.calls, ['list', 'list']);
  });

  test('a launch from a terminated tap: local payload first, else the FCM initial message', () async {
    notifications.launchedBy = tParentB.id;
    await build().start();
    expect(navigator.calls, ['list', 'detail:${tParentB.id}']);

    navigator.calls.clear();
    notifications = FakeMissedDoseNotifications();
    messages.initial = missed(tParentA.id);
    await build(android: false).start();
    expect(navigator.calls, ['list', 'detail:${tParentA.id}']);
  });

  test('an iOS alert tapped while running opens the parent', () async {
    await build(android: false).start();

    messages.opened.add(missed(tParentA.id));
    await pumpEventQueue();

    expect(navigator.calls, ['list', 'detail:${tParentA.id}']);
    expect(messages.presentCalls, 1);
  });

  test(
    'foreground dose_missed on Android shows the notification once',
    () async {
      await build().start();

      messages.foreground.add(missed(tParentA.id));
      messages.foreground.add({'type': 'sync', 'v': '2'});
      messages.foreground.add({'type': 'dose_missed'});
      await pumpEventQueue();

      expect(notifications.shown, [
        DoseMissedSignal(profileId: tParentA.id, eventId: '01E'),
      ]);
      expect(navigator.calls, isEmpty);
      expect(messages.presentCalls, 0);
    },
  );

  test(
    'foreground on iOS shows no local notification: iOS presents the alert',
    () async {
      await build(android: false).start();

      messages.foreground.add(missed(tParentA.id));
      await pumpEventQueue();

      expect(notifications.shown, isEmpty);
      expect(notifications.initialized, 0);
    },
  );

  test('parent mode ignores everything', () async {
    follower = false;
    notifications.launchedBy = tParentA.id;
    final coordinator = build();
    await coordinator.start();

    messages.foreground.add(missed(tParentA.id));
    await coordinator.open(tParentA.id);
    await pumpEventQueue();

    expect(notifications.initialized, 0);
    expect(notifications.shown, isEmpty);
    expect(navigator.calls, isEmpty);
  });

  test(
    'start runs once, and later once the device becomes a follower',
    () async {
      follower = false;
      final coordinator = build();
      await coordinator.start();
      expect(notifications.initialized, 0);

      follower = true;
      await coordinator.start();
      await coordinator.start();
      expect(notifications.initialized, 1);
    },
  );

  test('a failed setup still listens, and the next start retries it', () async {
    notifications.initializeFailures = 1;
    notifications.launchedBy = tParentB.id;
    final coordinator = build();

    await coordinator.start();
    expect(notifications.initialized, 0);
    expect(navigator.calls, ['list', 'detail:${tParentB.id}']);

    await coordinator.start();
    expect(notifications.initialized, 1);

    messages.foreground.add(missed(tParentA.id));
    await pumpEventQueue();
    expect(notifications.shown, [
      DoseMissedSignal(profileId: tParentA.id, eventId: '01E'),
    ]);
    expect(navigator.calls, ['list', 'detail:${tParentB.id}']);

    await coordinator.start();
    expect(notifications.initialized, 1);
  });
}
