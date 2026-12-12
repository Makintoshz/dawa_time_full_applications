import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/lifecycle/deletion_guard.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/settings/domain/usecases/delete_all_data.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/storage/app_database.dart';
import 'package:app/src/features/pairing/domain/usecases/recover_replaced_parent_device.dart';
import 'package:app/src/features/sync/data/datasources/sync_local_datasource.dart';
import 'package:app/src/features/sync/data/repositories/sync_repository_impl.dart';
import 'package:app/src/features/sync/domain/usecases/clear_local_parent_copy.dart';
import 'package:app/src/features/pairing/presentation/bloc/parent_status_bloc.dart';
import 'package:app/src/features/sync/domain/entities/profile_deleted_signal.dart';

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/alarm_fakes.dart';
import '../../../../helpers/mocks.dart';
import '../../../../helpers/test_database.dart';

void main() {
  late MockGetParentPairingState getState;
  late MockVerifyParentPairing verifyPairing;
  late MockRecoverReplacedParentDevice recover;
  late MockForgetDeletedProfile forgetDeleted;
  late StreamController<ProfileDeletedSignal> deletions;

  setUpAll(registerFallbacks);

  setUp(() {
    getState = MockGetParentPairingState();
    verifyPairing = MockVerifyParentPairing();
    recover = MockRecoverReplacedParentDevice();
    when(() => verifyPairing(any()))
        .thenAnswer((_) async => const Ok('01JPROFILE'));
    forgetDeleted = MockForgetDeletedProfile();
    when(() => forgetDeleted(any())).thenAnswer((_) async => const Ok(null));
    deletions = StreamController<ProfileDeletedSignal>.broadcast();
  });

  tearDown(() => deletions.close());

  ParentStatusBloc build() => ParentStatusBloc(
    getState: getState,
    verify: verifyPairing,
    recover: recover,
    forgetDeleted: forgetDeleted,
    profileDeleted: deletions.stream,
  );

  blocTest<ParentStatusBloc, ParentStatusState>(
    'a known profile id opens home, then verifies it',
    setUp: () =>
        when(() => getState(any()))
            .thenAnswer((_) async => const Ok('01JPROFILE')),
    build: build,
    act: (bloc) => bloc.add(const ParentStatusRequested()),
    expect: () => const [
      ParentStatusLoading(),
      ParentStatusPaired('01JPROFILE'),
    ],
    verify: (_) => verify(() => verifyPairing(any())).called(1),
  );

  blocTest<ParentStatusBloc, ParentStatusState>(
    'unattached shows the QR panel and does not poll',
    setUp: () =>
        when(() => getState(any())).thenAnswer((_) async => const Ok(null)),
    build: build,
    act: (bloc) => bloc.add(const ParentStatusRequested()),
    expect: () => const [ParentStatusLoading(), ParentStatusUnpaired()],
    verify: (_) => verifyNever(() => verifyPairing(any())),
  );

  blocTest<ParentStatusBloc, ParentStatusState>(
    'offline with no cached id shows the QR panel',
    setUp: () =>
        when(() => getState(any()))
            .thenAnswer((_) async => const Err(NetworkFailure())),
    build: build,
    act: (bloc) => bloc.add(const ParentStatusRequested()),
    expect: () => const [ParentStatusLoading(), ParentStatusUnpaired()],
  );

  blocTest<ParentStatusBloc, ParentStatusState>(
    'no cached id + 401 → registers again → QR panel with the replaced notice',
    setUp: () {
      when(() => getState(any()))
          .thenAnswer((_) async => const Err(AuthFailure()));
      when(() => recover(any())).thenAnswer((_) async => const Ok(null));
    },
    build: build,
    act: (bloc) => bloc.add(const ParentStatusRequested()),
    expect: () => const [
      ParentStatusLoading(),
      ParentStatusUnpaired(replaced: true),
    ],
    verify: (_) {
      verify(() => recover(any())).called(1);
      verifyNever(() => verifyPairing(any()));
    },
  );

  blocTest<ParentStatusBloc, ParentStatusState>(
    'no cached id + 401 with a failed re-registration shows the plain QR panel',
    setUp: () {
      when(() => getState(any()))
          .thenAnswer((_) async => const Err(AuthFailure()));
      when(() => recover(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
    },
    build: build,
    act: (bloc) => bloc.add(const ParentStatusRequested()),
    expect: () => const [ParentStatusLoading(), ParentStatusUnpaired()],
  );

  blocTest<ParentStatusBloc, ParentStatusState>(
    'a 401 while issuing the QR registers again and shows the replaced notice',
    setUp: () =>
        when(() => recover(any())).thenAnswer((_) async => const Ok(null)),
    build: build,
    seed: () => const ParentStatusUnpaired(),
    act: (bloc) => bloc.add(const ParentStatusRevoked()),
    expect: () => const [ParentStatusUnpaired(replaced: true)],
    verify: (_) => verify(() => recover(any())).called(1),
  );

  blocTest<ParentStatusBloc, ParentStatusState>(
    'a claimed QR switches to home and clears the replaced notice',
    build: build,
    seed: () => const ParentStatusUnpaired(replaced: true),
    act: (bloc) => bloc.add(const ParentPaired('01JPROFILE')),
    expect: () => const [ParentStatusPaired('01JPROFILE')],
  );

  group('poll', () {
    (ParentStatusBloc, List<ParentStatusState>) open(FakeAsync async) {
      when(() => getState(any()))
          .thenAnswer((_) async => const Ok('01JPROFILE'));
      final bloc = build();
      final states = <ParentStatusState>[];
      bloc.stream.listen(states.add);
      bloc.add(const ParentStatusRequested());
      async.flushMicrotasks();
      return (bloc, states);
    }

    void closeBloc(FakeAsync async, ParentStatusBloc bloc) {
      bloc.close();
      async.flushMicrotasks();
    }

    test('401 → registers again → QR panel with the replaced notice', () {
      fakeAsync((async) {
        when(() => verifyPairing(any()))
            .thenAnswer((_) async => const Err(AuthFailure()));
        when(() => recover(any())).thenAnswer((_) async => const Ok(null));
        final (bloc, states) = open(async);

        expect(states, const [
          ParentStatusLoading(),
          ParentStatusPaired('01JPROFILE'),
          ParentStatusUnpaired(replaced: true),
        ]);
        verify(() => recover(any())).called(1);

        async.elapse(const Duration(minutes: 5));
        verify(() => verifyPairing(any())).called(1);
        closeBloc(async, bloc);
      });
    });

    test(
      'a failed re-registration stays paired and retries on the next tick',
      () {
        fakeAsync((async) {
          when(() => verifyPairing(any()))
              .thenAnswer((_) async => const Err(AuthFailure()));
          var attempts = 0;
          when(() => recover(any())).thenAnswer(
            (_) async =>
                attempts++ == 0 ? const Err(NetworkFailure()) : const Ok(null),
          );
          final (bloc, _) = open(async);
          expect(bloc.state, const ParentStatusPaired('01JPROFILE'));

          async.elapse(const Duration(seconds: 60));
          expect(bloc.state, const ParentStatusUnpaired(replaced: true));
          verify(() => recover(any())).called(2);
          closeBloc(async, bloc);
        });
      },
    );

    test('API says unattached while paired → remote delete: wipe, QR with the deleted notice', () {
      fakeAsync((async) {
        when(() => verifyPairing(any()))
            .thenAnswer((_) async => const Ok(null));
        final (bloc, states) = open(async);

        expect(states.last, const ParentStatusUnpaired(deleted: true));
        verify(() => forgetDeleted(any())).called(1);
        verifyNever(() => recover(any()));

        async.elapse(const Duration(minutes: 5));
        verify(() => verifyPairing(any())).called(1);
        closeBloc(async, bloc);
      });
    });

    test('a network error changes nothing', () {
      fakeAsync((async) {
        when(() => verifyPairing(any()))
            .thenAnswer((_) async => const Err(NetworkFailure()));
        final (bloc, states) = open(async);

        async.elapse(const Duration(seconds: 60));
        expect(states, const [
          ParentStatusLoading(),
          ParentStatusPaired('01JPROFILE'),
        ]);
        verify(() => verifyPairing(any())).called(2);
        verifyNever(() => recover(any()));
        closeBloc(async, bloc);
      });
    });

    test('a different attached id replaces the cached one', () {
      fakeAsync((async) {
        when(() => verifyPairing(any()))
            .thenAnswer((_) async => const Ok('01JOTHER'));
        final (bloc, _) = open(async);

        expect(bloc.state, const ParentStatusPaired('01JOTHER'));
        closeBloc(async, bloc);
      });
    });

    test('verifies every 60 s while paired', () {
      fakeAsync((async) {
        final (bloc, _) = open(async);
        verify(() => verifyPairing(any())).called(1);

        async.elapse(const Duration(seconds: 59));
        verifyNever(() => verifyPairing(any()));
        async.elapse(const Duration(seconds: 1));
        verify(() => verifyPairing(any())).called(1);
        async.elapse(const Duration(seconds: 120));
        verify(() => verifyPairing(any())).called(2);
        closeBloc(async, bloc);
      });
    });

    test('paused stops the poll; resumed verifies at once and restarts it', () {
      fakeAsync((async) {
        final (bloc, _) = open(async);
        verify(() => verifyPairing(any())).called(1);

        bloc.add(const ParentStatusPaused());
        async.elapse(const Duration(minutes: 5));
        verifyNever(() => verifyPairing(any()));

        bloc.add(const ParentStatusResumed());
        async.flushMicrotasks();
        verify(() => verifyPairing(any())).called(1);
        async.elapse(const Duration(seconds: 60));
        verify(() => verifyPairing(any())).called(1);
        closeBloc(async, bloc);
      });
    });

    test('ticks never overlap a slow verify', () {
      fakeAsync((async) {
        final (bloc, _) = open(async);
        verify(() => verifyPairing(any())).called(1);
        when(() => verifyPairing(any())).thenAnswer(
          (_) => Future.delayed(
            const Duration(seconds: 90),
            () => const Ok<String?>('01JPROFILE'),
          ),
        );

        async.elapse(const Duration(seconds: 125));
        verify(() => verifyPairing(any())).called(1);
        closeBloc(async, bloc);
      });
    });

    test('close cancels the timer', () {
      fakeAsync((async) {
        final (bloc, _) = open(async);
        closeBloc(async, bloc);
        verify(() => verifyPairing(any())).called(1);

        async.elapse(const Duration(minutes: 5));
        verifyNever(() => verifyPairing(any()));
        expect(async.periodicTimerCount, 0);
      });
    });

    test('resume while unpaired does not verify', () {
      fakeAsync((async) {
        when(() => getState(any())).thenAnswer((_) async => const Ok(null));
        final bloc = build()..add(const ParentStatusRequested());
        async.flushMicrotasks();

        bloc.add(const ParentStatusResumed());
        async.elapse(const Duration(minutes: 2));
        verifyNever(() => verifyPairing(any()));
        closeBloc(async, bloc);
      });
    });
  });

  group('replaced phone wipe', () {
    late AppDatabase database;
    late SyncLocalDataSourceImpl local;
    late FakePhotoFileStore photos;
    late MockRegisterDevice registerDevice;
    late MockPairingRepository pairing;
    late MockCancelAllAlarms cancelAlarms;
    late MockClearLocalConfirmations clearConfirmations;

    setUp(() async {
      database = inMemoryAppDatabase();
      local = SyncLocalDataSourceImpl(database);
      photos = FakePhotoFileStore();
      await local.replaceUnlessOlder(tSnapshot5);
      await photos.write(tPhotoId, tJpeg);
      await photos.write(tPhotoId2, tJpeg);
      registerDevice = MockRegisterDevice();
      pairing = MockPairingRepository();
      when(() => getState(any()))
          .thenAnswer((_) async => const Err(AuthFailure()));
      when(() => pairing.clearPairedProfileId())
          .thenAnswer((_) async => const Ok(null));
      cancelAlarms = MockCancelAllAlarms();
      when(() => cancelAlarms(any())).thenAnswer((_) async => const Ok(null));
      clearConfirmations = MockClearLocalConfirmations();
      when(() => clearConfirmations(any()))
          .thenAnswer((_) async => const Ok(null));
    });

    tearDown(() => database.close());

    ParentStatusBloc buildReal({DeletionGuard? deleting}) {
      final guard = deleting ?? DeletionGuard();
      final repository = SyncRepositoryImpl(
        remote: MockSyncRemoteDataSource(),
        local: local,
        info: MockDeviceInfoDataSource(),
        photos: photos,
        pairedProfileId: () async => tSnapshot5.profileId,
      );
      return ParentStatusBloc(
        getState: getState,
        verify: verifyPairing,
        recover: RecoverReplacedParentDevice(
          registerDevice: registerDevice,
          repository: pairing,
          clearLocal: ClearLocalParentCopy(repository),
          cancelAlarms: cancelAlarms,
          clearConfirmations: clearConfirmations,
          deleting: guard,
        ),
        forgetDeleted: forgetDeleted,
        deleting: guard,
      );
    }

    Future<List<(ParentStatusState, int, int)>> wipeSeenAtReplaced(
      ParentStatusBloc bloc,
    ) async {
      final seen = <(ParentStatusState, int, int)>[];
      final db = await database.database;
      final sub = bloc.stream.listen((state) async {
        if (state == const ParentStatusUnpaired(replaced: true)) {
          final files = photos.files.length;
          final rows =
              (await db.query('sync_state')).length +
              (await db.query('local_medicines')).length +
              (await db.query('local_dose_times')).length;
          seen.add((state, rows, files));
        }
      });
      await bloc.stream.firstWhere(
        (s) => s == const ParentStatusUnpaired(replaced: true),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      return seen;
    }

    test('no cached id + 401: the copy and photo files are gone before the replaced state', () async {
      when(() => registerDevice(any()))
          .thenAnswer((_) async => const Ok(tParentSession));
      final bloc = buildReal();

      bloc.add(const ParentStatusRequested());
      final seen = await wipeSeenAtReplaced(bloc);

      expect(seen, [(const ParentStatusUnpaired(replaced: true), 0, 0)]);
      await bloc.close();
    });

    test(
      'poll from paired: verify answers 401 → register → wipe → replaced state',
      () async {
        when(() => getState(any()))
            .thenAnswer((_) async => Ok(tSnapshot5.profileId));
        when(() => verifyPairing(any()))
            .thenAnswer((_) async => const Err(AuthFailure()));
        when(() => registerDevice(any()))
            .thenAnswer((_) async => const Ok(tParentSession));
        final bloc = buildReal();

        bloc.add(const ParentStatusRequested());
        final seen = await wipeSeenAtReplaced(bloc);

        expect(seen, [(const ParentStatusUnpaired(replaced: true), 0, 0)]);
        verify(() => registerDevice(any())).called(1);
        verify(() => pairing.clearPairedProfileId()).called(1);
        await bloc.close();
      },
    );

    test('a 401 during a parent delete-all registers no new device', () async {
      final guard = DeletionGuard();
      final bloc = buildReal(deleting: guard);
      final devices = MockDeviceRepository();
      final wipe = MockWipeLocalDevice();
      when(() => wipe(any())).thenAnswer((_) async => const Ok(null));
      when(() => devices.deleteRemote()).thenAnswer((_) async {
        bloc.add(const ParentStatusRequested());
        await bloc.stream.firstWhere((s) => s is ParentStatusUnpaired);
        return const Ok(null);
      });

      final result = await DeleteAllData(
        devices: devices,
        wipe: wipe,
        guard: guard,
      )(DeviceRole.parent);

      expect(result, isA<Ok<void>>());
      expect(bloc.state, const ParentStatusUnpaired());
      expect(guard.isActive, isFalse);
      verifyNever(() => registerDevice(any()));
      verifyNever(() => pairing.clearPairedProfileId());
      await bloc.close();
    });

    test('the poll skips its verify while a delete-all runs', () async {
      when(() => getState(any()))
          .thenAnswer((_) async => Ok(tSnapshot5.profileId));
      when(() => verifyPairing(any()))
          .thenAnswer((_) async => const Err(AuthFailure()));
      final guard = DeletionGuard()..begin();
      final bloc = buildReal(deleting: guard);

      bloc.add(const ParentStatusRequested());
      await bloc.stream.firstWhere((s) => s is ParentStatusPaired);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(bloc.state, ParentStatusPaired(tSnapshot5.profileId));
      verifyNever(() => verifyPairing(any()));
      verifyNever(() => registerDevice(any()));
      await bloc.close();
    });

    test('poll from paired: a failed register wipes nothing and the state stays paired', () async {
      when(() => getState(any()))
          .thenAnswer((_) async => Ok(tSnapshot5.profileId));
      when(() => verifyPairing(any()))
          .thenAnswer((_) async => const Err(AuthFailure()));
      when(() => registerDevice(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
      final bloc = buildReal();
      final states = <ParentStatusState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const ParentStatusRequested());
      await untilCalled(() => registerDevice(any()));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(states, [
        const ParentStatusLoading(),
        ParentStatusPaired(tSnapshot5.profileId),
      ]);
      expect(bloc.state, ParentStatusPaired(tSnapshot5.profileId));
      expect(await local.read(), isNotNull);
      expect(photos.files, hasLength(2));
      verifyNever(() => pairing.clearPairedProfileId());
      await sub.cancel();
      await bloc.close();
    });
  });

  group('remote delete', () {
    blocTest<ParentStatusBloc, ParentStatusState>(
      'a foreground profile_deleted for the paired id wipes and shows the deleted notice',
      build: build,
      seed: () => const ParentStatusPaired('01JPROFILE'),
      act: (bloc) => deletions.add(const ProfileDeletedSignal('01JPROFILE')),
      wait: const Duration(milliseconds: 10),
      expect: () => const [ParentStatusUnpaired(deleted: true)],
      verify: (_) {
        verify(() => forgetDeleted(any())).called(1);
        verifyNever(() => recover(any()));
      },
    );

    blocTest<ParentStatusBloc, ParentStatusState>(
      'a profile_deleted for another profile id is ignored',
      build: build,
      seed: () => const ParentStatusPaired('01JPROFILE'),
      act: (bloc) => deletions.add(const ProfileDeletedSignal('01JOTHER')),
      wait: const Duration(milliseconds: 10),
      expect: () => const <ParentStatusState>[],
      verify: (_) => verifyNever(() => forgetDeleted(any())),
    );

    blocTest<ParentStatusBloc, ParentStatusState>(
      'a profile_deleted while unpaired is ignored',
      build: build,
      seed: () => const ParentStatusUnpaired(),
      act: (bloc) => deletions.add(const ProfileDeletedSignal('01JPROFILE')),
      wait: const Duration(milliseconds: 10),
      expect: () => const <ParentStatusState>[],
      verify: (_) => verifyNever(() => forgetDeleted(any())),
    );

    blocTest<ParentStatusBloc, ParentStatusState>(
      'the snapshot 404 (no id) wipes and shows the deleted notice',
      build: build,
      seed: () => const ParentStatusPaired('01JPROFILE'),
      act: (bloc) => bloc.add(const ParentProfileDeletedRemotely()),
      expect: () => const [ParentStatusUnpaired(deleted: true)],
      verify: (_) => verify(() => forgetDeleted(any())).called(1),
    );

    blocTest<ParentStatusBloc, ParentStatusState>(
      'a 401 on verify still runs the replaced-phone path, not the delete',
      setUp: () {
        when(() => getState(any()))
            .thenAnswer((_) async => const Ok('01JPROFILE'));
        when(() => verifyPairing(any()))
            .thenAnswer((_) async => const Err(AuthFailure()));
        when(() => recover(any())).thenAnswer((_) async => const Ok(null));
      },
      build: build,
      act: (bloc) => bloc.add(const ParentStatusRequested()),
      expect: () => const [
        ParentStatusLoading(),
        ParentStatusPaired('01JPROFILE'),
        ParentStatusUnpaired(replaced: true),
      ],
      verify: (_) => verifyNever(() => forgetDeleted(any())),
    );
  });
}
