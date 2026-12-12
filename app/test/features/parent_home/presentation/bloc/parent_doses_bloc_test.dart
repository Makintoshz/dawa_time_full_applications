import 'dart:async';

import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/alarms/domain/entities/dose_slot.dart';
import 'package:app/src/features/alarms/domain/entities/parent_doses.dart';
import 'package:app/src/features/parent_home/presentation/bloc/parent_doses_bloc.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/alarm_data.dart';
import '../../../../helpers/parent_home_fakes.dart';

void main() {
  late MockGetParentDoses getDoses;
  late MockWatchConfirmations watch;
  late StreamController<void> confirmations;
  late DateTime now;

  final t14 = DateTime.utc(2026, 12, 7, 11);
  final t20 = DateTime.utc(2026, 12, 7, 17);
  HomeSlot slotAt(DateTime at, int hour, {bool past = false}) => HomeSlot(
    slot: DoseSlot(
      profileId: tAlarmProfile,
      scheduledAt: at,
      medicines: [alarmMedicine('m$hour')],
    ),
    hour: hour,
    minute: 0,
    past: past,
  );
  final before = ParentDoses(
    next: slotAt(t14, 14),
    nextIsLaterDay: false,
    today: [slotAt(t20, 20)],
    refreshAt: t14,
  );
  final after = ParentDoses(
    next: slotAt(t20, 20),
    nextIsLaterDay: false,
    today: [slotAt(t14, 14, past: true)],
    refreshAt: t20,
  );

  setUpAll(() => registerFallbackValue(const NoParams()));

  setUp(() {
    getDoses = MockGetParentDoses();
    watch = MockWatchConfirmations();
    confirmations = StreamController<void>.broadcast();
    when(() => watch()).thenAnswer((_) => confirmations.stream);
    now = DateTime.utc(2026, 12, 7, 10, 59);
  });

  ParentDosesBloc build() => ParentDosesBloc(
    getDoses: getDoses,
    watchConfirmations: watch,
    clock: () => now,
  );

  test('start loads the doses', () {
    fakeAsync((async) {
      when(() => getDoses(any())).thenAnswer((_) async => Ok(before));
      final bloc = build()..add(const ParentDosesStarted());
      async.flushMicrotasks();
      expect(bloc.state, ParentDosesLoaded(before));
      bloc.close();
      async.flushMicrotasks();
    });
  });

  test(
    'a failed first read shows empty; a later failure keeps the last view',
    () {
      fakeAsync((async) {
        when(() => getDoses(any()))
            .thenAnswer((_) async => const Err(CacheFailure()));
        final bloc = build()..add(const ParentDosesStarted());
        async.flushMicrotasks();
        expect(bloc.state, const ParentDosesLoaded(ParentDoses.empty));

        when(() => getDoses(any())).thenAnswer((_) async => Ok(before));
        bloc.add(const ParentDosesRefreshed());
        async.flushMicrotasks();
        when(() => getDoses(any()))
            .thenAnswer((_) async => const Err(CacheFailure()));
        bloc.add(const ParentDosesRefreshed());
        async.flushMicrotasks();
        expect(bloc.state, ParentDosesLoaded(before));
        bloc.close();
        async.flushMicrotasks();
      });
    },
  );

  test('a failed read keeps the last view and retries after 30 s, so the home keeps advancing', () {
    fakeAsync((async) {
      when(() => getDoses(any())).thenAnswer((_) async => Ok(before));
      final bloc = build()..add(const ParentDosesStarted());
      async.flushMicrotasks();
      when(() => getDoses(any()))
          .thenAnswer((_) async => const Err(CacheFailure()));
      bloc.add(const ParentDosesRefreshed());
      async.flushMicrotasks();
      expect(bloc.state, ParentDosesLoaded(before));
      expect(async.pendingTimers, hasLength(1));

      when(() => getDoses(any())).thenAnswer((_) async => Ok(after));
      async.elapse(ParentDosesBloc.retryAfter - const Duration(seconds: 1));
      expect(bloc.state, ParentDosesLoaded(before));
      async.elapse(const Duration(seconds: 1));
      expect(bloc.state, ParentDosesLoaded(after));
      verify(() => getDoses(any())).called(3);
      bloc.close();
      async.flushMicrotasks();
    });
  });

  test('a confirmation and a copy change (refresh) load again', () {
    fakeAsync((async) {
      when(() => getDoses(any())).thenAnswer((_) async => Ok(before));
      final bloc = build()..add(const ParentDosesStarted());
      async.flushMicrotasks();

      when(() => getDoses(any())).thenAnswer((_) async => Ok(after));
      confirmations.add(null);
      async.flushMicrotasks();
      expect(bloc.state, ParentDosesLoaded(after));

      bloc.add(const ParentDosesRefreshed());
      async.flushMicrotasks();
      verify(() => getDoses(any())).called(3);
      bloc.close();
      async.flushMicrotasks();
    });
  });

  test(
    'time passes 13:59 → 14:00 with no other event: the next dose moves on',
    () {
      fakeAsync((async) {
        when(() => getDoses(any())).thenAnswer((_) async => Ok(before));
        final bloc = build()..add(const ParentDosesStarted());
        async.flushMicrotasks();
        when(() => getDoses(any())).thenAnswer((_) async => Ok(after));

        async.elapse(const Duration(seconds: 59));
        expect(bloc.state, ParentDosesLoaded(before));
        now = t14;
        async.elapse(const Duration(seconds: 1));
        expect(bloc.state, ParentDosesLoaded(after));
        verify(() => getDoses(any())).called(2);
        bloc.close();
        async.flushMicrotasks();
      });
    },
  );

  test(
    'a refresh re-arms one timer only; close cancels it and the subscription',
    () {
      fakeAsync((async) {
        when(() => getDoses(any())).thenAnswer((_) async => Ok(before));
        final bloc = build()..add(const ParentDosesStarted());
        async.flushMicrotasks();
        bloc.add(const ParentDosesRefreshed());
        bloc.add(const ParentDosesRefreshed());
        async.flushMicrotasks();
        expect(async.pendingTimers, hasLength(1));

        bloc.close();
        async.flushMicrotasks();
        expect(async.pendingTimers, isEmpty);
        expect(confirmations.hasListener, isFalse);
      });
    },
  );

  test('a refresh time already passed fires at once', () {
    fakeAsync((async) {
      now = t14.add(const Duration(minutes: 1));
      when(() => getDoses(any())).thenAnswer((_) async => Ok(before));
      final bloc = build()..add(const ParentDosesStarted());
      async.flushMicrotasks();
      when(() => getDoses(any())).thenAnswer((_) async => Ok(after));
      async.elapse(Duration.zero);
      expect(bloc.state, ParentDosesLoaded(after));
      bloc.close();
      async.flushMicrotasks();
    });
  });
}
