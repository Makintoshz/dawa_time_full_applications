import 'dart:async';

import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/sync/domain/entities/parent_snapshot.dart';
import 'package:app/src/features/sync/presentation/bloc/parent_medicines_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/alarm_fakes.dart';
import '../../../../helpers/mocks.dart';

const _v6 = ParentSnapshot(
  profileId: '01JPROFILEA',
  displayName: 'الوالدة',
  timezone: 'Asia/Riyadh',
  version: 6,
  medicines: [tMedicine2],
);

void main() {
  late MockGetLocalSnapshot getLocal;
  late MockSyncParentSnapshot sync;
  late MockHandleSyncSignal handleSignal;
  late FakeSyncSignalSource signals;
  late FakeConnectivitySource connectivity;
  late MockScheduleBackgroundSync schedule;
  late MockSendPendingConfirmations send;

  setUpAll(registerFallbacks);

  setUp(() {
    getLocal = MockGetLocalSnapshot();
    sync = MockSyncParentSnapshot();
    handleSignal = MockHandleSyncSignal();
    signals = FakeSyncSignalSource();
    connectivity = FakeConnectivitySource();
    schedule = MockScheduleBackgroundSync();
    when(() => schedule(any())).thenAnswer((_) async => const Ok(null));
    when(() => handleSignal(any())).thenAnswer((_) async => const Ok(_v6));
    send = MockSendPendingConfirmations();
    when(() => send(any())).thenAnswer((_) async => const Ok(null));
  });

  ParentMedicinesBloc build({DateTime? now}) => ParentMedicinesBloc(
    getLocal: getLocal,
    sync: sync,
    handleSignal: handleSignal,
    signals: signals,
    connectivity: connectivity,
    schedule: schedule,
    sendOutbox: send,
    now: () => now ?? tToday.toDateTime(),
  );

  blocTest<ParentMedicinesBloc, ParentMedicinesState>(
    'medicines that ended before today are left out; one ending today stays',
    setUp: () {
      when(() => getLocal(any())).thenAnswer((_) async => const Ok(tSnapshot5));
      when(() => sync(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
    },
    build: () => build(now: DateTime(2027, 1, 1, 0, 5)),
    act: (bloc) => bloc.add(const ParentMedicinesStarted()),
    expect: () => const [
      ParentMedicinesLoaded([tMedicine]),
    ],
  );

  blocTest<ParentMedicinesBloc, ParentMedicinesState>(
    'a medicine ending today is still shown',
    setUp: () {
      when(() => getLocal(any())).thenAnswer((_) async => const Ok(tSnapshot5));
      when(() => sync(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
    },
    build: () => build(now: DateTime(2026, 12, 31, 23, 59)),
    act: (bloc) => bloc.add(const ParentMedicinesStarted()),
    expect: () => const [
      ParentMedicinesLoaded([tMedicine, tMedicine2]),
    ],
  );

  blocTest<ParentMedicinesBloc, ParentMedicinesState>(
    'started: the local copy first, one sync, then the re-read copy',
    setUp: () {
      var reads = 0;
      when(() => getLocal(any())).thenAnswer(
        (_) async => reads++ == 0 ? const Ok(tSnapshot5) : const Ok(_v6),
      );
      when(() => sync(any())).thenAnswer((_) async => const Ok(_v6));
    },
    build: build,
    act: (bloc) => bloc.add(const ParentMedicinesStarted()),
    expect: () => const [
      ParentMedicinesLoaded([tMedicine, tMedicine2]),
      ParentMedicinesLoaded([tMedicine2]),
    ],
    verify: (_) => verify(() => sync(any())).called(1),
  );

  blocTest<ParentMedicinesBloc, ParentMedicinesState>(
    'no copy yet shows the empty list',
    setUp: () {
      when(() => getLocal(any())).thenAnswer((_) async => const Ok(null));
      when(() => sync(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
    },
    build: build,
    act: (bloc) => bloc.add(const ParentMedicinesStarted()),
    expect: () => const [ParentMedicinesLoaded([])],
  );

  blocTest<ParentMedicinesBloc, ParentMedicinesState>(
    'offline: a failed sync keeps the shown list and adds no error',
    setUp: () {
      when(() => getLocal(any())).thenAnswer((_) async => const Ok(tSnapshot5));
      when(() => sync(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
    },
    build: build,
    act: (bloc) => bloc.add(const ParentMedicinesStarted()),
    expect: () => const [
      ParentMedicinesLoaded([tMedicine, tMedicine2]),
    ],
  );

  blocTest<ParentMedicinesBloc, ParentMedicinesState>(
    'resumed: syncs again and re-reads',
    setUp: () {
      when(() => getLocal(any())).thenAnswer((_) async => const Ok(_v6));
      when(() => sync(any())).thenAnswer((_) async => const Ok(_v6));
    },
    build: build,
    seed: () => const ParentMedicinesLoaded([tMedicine]),
    act: (bloc) => bloc.add(const ParentMedicinesResumed()),
    expect: () => const [
      ParentMedicinesLoaded([tMedicine2]),
    ],
    verify: (_) => verify(() => sync(any())).called(1),
  );

  blocTest<ParentMedicinesBloc, ParentMedicinesState>(
    'a sync push goes through HandleSyncSignal, then re-reads',
    setUp: () {
      when(() => getLocal(any())).thenAnswer((_) async => const Ok(_v6));
    },
    build: build,
    seed: () => const ParentMedicinesLoaded([tMedicine]),
    act: (bloc) => signals.controller.add(tSyncSignal6),
    wait: const Duration(milliseconds: 10),
    expect: () => const [
      ParentMedicinesLoaded([tMedicine2]),
    ],
    verify: (_) {
      verify(() => handleSignal(tSyncSignal6)).called(1);
      verifyNever(() => sync(any()));
    },
  );

  group('the snapshot answers 404', () {
    blocTest<ParentMedicinesBloc, ParentMedicinesState>(
      'on start: the local list, then gone; later events change nothing',
      setUp: () {
        when(() => getLocal(any()))
            .thenAnswer((_) async => const Ok(tSnapshot5));
        when(() => sync(any()))
            .thenAnswer((_) async => const Err(NotFoundFailure()));
      },
      build: build,
      act: (bloc) async {
        bloc.add(const ParentMedicinesStarted());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const ParentMedicinesResumed());
      },
      wait: const Duration(milliseconds: 10),
      expect: () => const [
        ParentMedicinesLoaded([tMedicine, tMedicine2]),
        ParentMedicinesGone(),
      ],
      verify: (_) => verify(() => sync(any())).called(1),
    );

    blocTest<ParentMedicinesBloc, ParentMedicinesState>(
      'a sync push whose pull answers 404: gone',
      setUp: () {
        when(() => handleSignal(any()))
            .thenAnswer((_) async => const Err(NotFoundFailure()));
      },
      build: build,
      seed: () => const ParentMedicinesLoaded([tMedicine]),
      act: (bloc) => signals.controller.add(tSyncSignal6),
      wait: const Duration(milliseconds: 10),
      expect: () => const [ParentMedicinesGone()],
    );

    blocTest<ParentMedicinesBloc, ParentMedicinesState>(
      'other failures keep the list',
      setUp: () {
        when(() => getLocal(any()))
            .thenAnswer((_) async => const Ok(tSnapshot5));
        when(() => sync(any()))
            .thenAnswer((_) async => const Err(ServerFailure()));
      },
      build: build,
      act: (bloc) => bloc.add(const ParentMedicinesStarted()),
      expect: () => const [
        ParentMedicinesLoaded([tMedicine, tMedicine2]),
      ],
    );
  });

  test('closing cancels the push subscription', () async {
    final bloc = build();
    expect(signals.controller.hasListener, isTrue);
    await bloc.close();
    expect(signals.controller.hasListener, isFalse);
  });

  blocTest<ParentMedicinesBloc, ParentMedicinesState>(
    'the loaded state carries the local photo paths',
    setUp: () {
      when(() => getLocal(any())).thenAnswer(
        (_) async => const Ok(
          ParentSnapshot(
            profileId: '01JPROFILEA',
            displayName: 'الوالدة',
            timezone: 'Asia/Riyadh',
            version: 5,
            medicines: [tMedicineWithPhoto, tMedicine2],
            photoPaths: {tPhotoId: '/p/$tPhotoId.jpg'},
          ),
        ),
      );
      when(() => sync(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
    },
    build: build,
    act: (bloc) => bloc.add(const ParentMedicinesStarted()),
    expect: () => const [
      ParentMedicinesLoaded(
        [tMedicineWithPhoto, tMedicine2],
        photoPaths: {tPhotoId: '/p/$tPhotoId.jpg'},
      ),
    ],
    verify: (bloc) {
      final state = bloc.state as ParentMedicinesLoaded;
      expect(state.photoPathOf(tMedicineWithPhoto), '/p/$tPhotoId.jpg');
      expect(state.photoPathOf(tMedicine2), isNull);
    },
  );

  group('network return and background schedule', () {
    setUp(() {
      when(() => getLocal(any())).thenAnswer((_) async => const Ok(tSnapshot5));
      when(() => sync(any())).thenAnswer((_) async => const Ok(tSnapshot5));
    });

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 10));

    test('exactly one extra sync on the offline → online edge; none for the first or a repeated online', () async {
      final bloc = build();
      bloc.add(const ParentMedicinesStarted());
      await settle();
      verify(() => sync(any())).called(1);

      connectivity.set(true);
      await settle();
      verifyNever(() => sync(any()));

      connectivity.set(false);
      await settle();
      verifyNever(() => sync(any()));

      connectivity.set(true);
      await settle();
      verify(() => sync(any())).called(1);

      connectivity.set(true);
      await settle();
      verifyNever(() => sync(any()));
      await bloc.close();
    });

    test(
      'a failed sync on network return keeps the list and adds no error state',
      () async {
        final bloc = build();
        bloc.add(const ParentMedicinesStarted());
        await settle();
        final before = bloc.state;
        when(() => sync(any()))
            .thenAnswer((_) async => const Err(NetworkFailure()));

        connectivity.set(false);
        connectivity.set(true);
        await settle();

        expect(bloc.state, before);
        await bloc.close();
      },
    );

    test(
      'Started schedules the background sync once; errors are ignored',
      () async {
        when(() => schedule(any())).thenThrow(StateError('plugin missing'));
        final bloc = build();
        bloc
          ..add(const ParentMedicinesStarted())
          ..add(const ParentMedicinesStarted())
          ..add(const ParentMedicinesResumed());
        await settle();

        verify(() => schedule(any())).called(1);
        expect(bloc.state, isA<ParentMedicinesLoaded>());
        await bloc.close();
      },
    );

    test(
      'sends the outbox on start, resume and the offline → online edge only',
      () async {
        final bloc = build();
        bloc.add(const ParentMedicinesStarted());
        await settle();
        verify(() => send(any())).called(1);

        bloc.add(const ParentMedicinesResumed());
        await settle();
        verify(() => send(any())).called(1);

        connectivity.set(true);
        await settle();
        verifyNever(() => send(any()));

        connectivity.set(false);
        await settle();
        verifyNever(() => send(any()));

        connectivity.set(true);
        await settle();
        verify(() => send(any())).called(1);

        connectivity.set(true);
        await settle();
        verifyNever(() => send(any()));
        await bloc.close();
      },
    );

    for (final (name, answer) in <(String, Future<Result<void>> Function())>[
      ('fails', () async => const Err(NetworkFailure())),
      ('throws', () async => throw StateError('boom')),
      ('hangs', () => Completer<Result<void>>().future),
    ]) {
      test('a send that $name changes no state and blocks no sync', () async {
        when(() => send(any())).thenAnswer((_) => answer());
        final bloc = build();
        final states = <ParentMedicinesState>[];
        final sub = bloc.stream.listen(states.add);
        bloc.add(const ParentMedicinesStarted());
        await settle();
        bloc.add(const ParentMedicinesResumed());
        await settle();

        verify(() => sync(any())).called(2);
        expect(
          states,
          everyElement(const ParentMedicinesLoaded([tMedicine, tMedicine2])),
        );
        await sub.cancel();
        await bloc.close();
      });
    }

    test('a send that throws synchronously is swallowed', () async {
      when(() => send(any())).thenThrow(StateError('sync throw'));
      final bloc = build();
      bloc.add(const ParentMedicinesStarted());
      await settle();
      expect(bloc.state, isA<ParentMedicinesLoaded>());
      await bloc.close();
    });
  });
}
