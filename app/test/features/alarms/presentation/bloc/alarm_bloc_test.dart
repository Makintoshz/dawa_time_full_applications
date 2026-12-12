import 'package:app/src/core/error/failures.dart';

import 'dart:async';

import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/alarms/domain/entities/alarm_slot.dart';
import 'package:app/src/features/alarms/domain/entities/dose_slot.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/alarms/presentation/bloc/alarm_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/alarm_data.dart';
import '../../../../helpers/alarm_fakes.dart';

final tSlot = AlarmSlot(
  slot: DoseSlot(
    profileId: tAlarmProfile,
    scheduledAt: DateTime.utc(2026, 12, 7, 5),
    medicines: [alarmMedicine('m1'), alarmMedicine('m2')],
  ),
  ring: 1,
  platformId: 'p1',
);

void main() {
  late MockConfirmSlot confirm;
  late MockStopRing stopRing;
  late FakeHaptics haptics;
  late MockSendPendingConfirmations send;
  final tapAt = DateTime.utc(2026, 12, 7, 5, 2);

  setUpAll(() {
    registerFallbackValue((slot: tSlot, takenAt: DateTime.utc(2026)));
    registerFallbackValue(const NoParams());
  });

  setUp(() {
    confirm = MockConfirmSlot();
    stopRing = MockStopRing();
    haptics = FakeHaptics();
    when(() => confirm(any())).thenAnswer((_) async => const Ok(null));
    when(() => stopRing(any())).thenAnswer((_) async => const Ok(null));
    send = MockSendPendingConfirmations();
    when(() => send(any())).thenAnswer((_) async => const Ok(null));
  });

  AlarmBloc build([AlarmSlot? slot]) => AlarmBloc(
    slot: slot ?? tSlot,
    confirm: confirm,
    stopRing: stopRing,
    haptics: haptics,
    sendOutbox: send,
    clock: () => tapAt,
  );

  test(
    'starts ringing',
    () => expect(build().state, const AlarmScreenState(AlarmStatus.ringing)),
  );

  test('confirm: stores the slot at the tap time, haptic, «تم» for 2 s, then closed', () {
    fakeAsync((async) {
      final bloc = build();
      final states = <AlarmStatus>[];
      bloc.stream.listen((s) => states.add(s.status));
      bloc
        ..add(const AlarmStarted())
        ..add(const AlarmConfirmed());
      async.flushMicrotasks();

      verify(() => confirm((slot: tSlot, takenAt: tapAt))).called(1);
      expect(haptics.successes, 1);
      expect(states, [AlarmStatus.done]);

      async.elapse(const Duration(milliseconds: 1999));
      expect(states, [AlarmStatus.done]);
      async.elapse(const Duration(milliseconds: 1));
      expect(states, [AlarmStatus.done, AlarmStatus.closed]);

      async.elapse(const Duration(minutes: 6));
      verifyNever(() => stopRing(any()));
      bloc.close();
      async.flushMicrotasks();
    });
  });

  blocTest<AlarmBloc, AlarmScreenState>(
    'a failed local write still shows «تم ✓»',
    setUp: () =>
        when(() => confirm(any()))
            .thenAnswer((_) async => const Err(CacheFailure())),
    build: build,
    act: (bloc) => bloc.add(const AlarmConfirmed()),
    expect: () => [const AlarmScreenState(AlarmStatus.done)],
  );

  blocTest<AlarmBloc, AlarmScreenState>(
    'snooze stops the sound and closes; nothing is confirmed',
    build: build,
    act: (bloc) => bloc.add(const AlarmSnoozed()),
    expect: () => [const AlarmScreenState(AlarmStatus.closed)],
    verify: (_) {
      verify(() => stopRing('p1')).called(1);
      verifyNever(() => confirm(any()));
    },
  );

  blocTest<AlarmBloc, AlarmScreenState>(
    'a second tap after confirm or snooze does nothing',
    build: build,
    act: (bloc) => bloc
      ..add(const AlarmConfirmed())
      ..add(const AlarmConfirmed())
      ..add(const AlarmSnoozed()),
    expect: () => [const AlarmScreenState(AlarmStatus.done)],
    verify: (_) => verify(() => confirm(any())).called(1),
  );

  test('5 minutes without action: the sound stops, the screen stays', () {
    fakeAsync((async) {
      final bloc = build()..add(const AlarmStarted());
      async.elapse(const Duration(minutes: 4, seconds: 59));
      verifyNever(() => stopRing(any()));
      async.elapse(const Duration(seconds: 1));
      verify(() => stopRing('p1')).called(1);
      expect(bloc.state.status, AlarmStatus.quiet);

      bloc.add(const AlarmConfirmed());
      async.flushMicrotasks();
      expect(bloc.state.status, AlarmStatus.done);
      bloc.close();
      async.flushMicrotasks();
    });
  });

  test('confirm sends the outbox once, after the local write', () {
    fakeAsync((async) {
      final calls = <String>[];
      when(() => confirm(any())).thenAnswer((_) async {
        calls.add('confirm');
        return const Ok(null);
      });
      when(() => send(any())).thenAnswer((_) async {
        calls.add('send');
        return const Ok(null);
      });
      final bloc = build()..add(const AlarmConfirmed());
      async.flushMicrotasks();
      expect(calls, ['confirm', 'send']);
      async.elapse(const Duration(seconds: 3));
      verify(() => send(any())).called(1);
      bloc.close();
      async.flushMicrotasks();
    });
  });

  for (final (name, answer) in <(String, Future<Result<void>> Function())>[
    ('fails', () async => const Err(NetworkFailure())),
    ('throws', () async => throw StateError('boom')),
    ('hangs', () => Completer<Result<void>>().future),
  ]) {
    test('a send that $name still shows done for 2 s, then closed', () {
      fakeAsync((async) {
        when(() => send(any())).thenAnswer((_) => answer());
        final bloc = build();
        final states = <AlarmStatus>[];
        bloc.stream.listen((s) => states.add(s.status));
        bloc.add(const AlarmConfirmed());
        async.flushMicrotasks();
        expect(states, [AlarmStatus.done]);
        async.elapse(const Duration(seconds: 2));
        expect(states, [AlarmStatus.done, AlarmStatus.closed]);
        bloc.close();
        async.flushMicrotasks();
      });
    });
  }

  blocTest<AlarmBloc, AlarmScreenState>(
    'snooze sends nothing',
    build: build,
    act: (bloc) => bloc.add(const AlarmSnoozed()),
    verify: (_) => verifyNever(() => send(any())),
  );

  group('silent late-tap slot', () {
    final silent = AlarmSlot.late(
      slot: tSlot.slot,
      photoPaths: const {'ph': '/p.jpg'},
    );

    test('AlarmSlot.late is ring 0 without platform id; a ringing slot is not silent', () {
      expect((silent.ring, silent.platformId, silent.isSilent), (0, '', true));
      expect(tSlot.isSilent, isFalse);
    });

    test('starts quiet; no 5-minute timeout, so nothing is stopped', () {
      fakeAsync((async) {
        final bloc = build(silent);
        expect(bloc.state, const AlarmScreenState(AlarmStatus.quiet));
        final states = <AlarmStatus>[];
        bloc.stream.listen((s) => states.add(s.status));
        bloc.add(const AlarmStarted());
        async.elapse(const Duration(minutes: 10));

        expect(states, isEmpty);
        verifyNever(() => stopRing(any()));
        bloc.close();
        async.flushMicrotasks();
      });
    });

    test('confirm stores the slot at the tap time, sends the outbox, done, then closed; never stops a ring', () {
      fakeAsync((async) {
        final bloc = build(silent);
        final states = <AlarmStatus>[];
        bloc.stream.listen((s) => states.add(s.status));
        bloc
          ..add(const AlarmStarted())
          ..add(const AlarmConfirmed());
        async.flushMicrotasks();
        verify(() => confirm((slot: silent, takenAt: tapAt))).called(1);
        verify(() => send(any())).called(1);
        expect(haptics.successes, 1);

        async.elapse(const Duration(seconds: 2));
        expect(states, [AlarmStatus.done, AlarmStatus.closed]);
        verifyNever(() => stopRing(any()));
        bloc.close();
        async.flushMicrotasks();
      });
    });

    blocTest<AlarmBloc, AlarmScreenState>(
      'snooze closes without a stop',
      build: () => build(silent),
      act: (bloc) => bloc.add(const AlarmSnoozed()),
      expect: () => [const AlarmScreenState(AlarmStatus.closed)],
      verify: (_) => verifyNever(() => stopRing(any())),
    );
  });
}
