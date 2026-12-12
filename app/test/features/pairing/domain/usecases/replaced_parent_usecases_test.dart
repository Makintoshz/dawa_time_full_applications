import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/lifecycle/deletion_guard.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/pairing/domain/usecases/recover_replaced_parent_device.dart';
import 'package:app/src/features/pairing/domain/usecases/verify_parent_pairing.dart';
import 'package:app/src/features/parents/domain/usecases/unlink_parent.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/alarm_fakes.dart';
import '../../../../helpers/mocks.dart';

void main() {
  late MockPairingRepository repository;
  late MockRegisterDevice registerDevice;

  setUpAll(registerFallbacks);

  setUp(() {
    repository = MockPairingRepository();
    registerDevice = MockRegisterDevice();
  });

  test('VerifyParentPairing asks the API, not the cache', () async {
    when(() => repository.fetchAttachedProfileId())
        .thenAnswer((_) async => const Err(AuthFailure()));

    expect(
      (await VerifyParentPairing(repository)(const NoParams())).failureOrNull,
      const AuthFailure(),
    );
    verifyNever(() => repository.readPairedProfileId());
  });

  group('RecoverReplacedParentDevice', () {
    late MockClearLocalParentCopy clearLocal;
    late MockCancelAllAlarms cancelAlarms;
    late MockClearLocalConfirmations clearConfirmations;

    setUp(() {
      clearLocal = MockClearLocalParentCopy();
      cancelAlarms = MockCancelAllAlarms();
      clearConfirmations = MockClearLocalConfirmations();
      when(() => clearLocal(any())).thenAnswer((_) async => const Ok(null));
      when(() => cancelAlarms(any())).thenAnswer((_) async => const Ok(null));
      when(() => clearConfirmations(any()))
          .thenAnswer((_) async => const Ok(null));
    });

    RecoverReplacedParentDevice build({DeletionGuard? deleting}) =>
        RecoverReplacedParentDevice(
          registerDevice: registerDevice,
          repository: repository,
          clearLocal: clearLocal,
          cancelAlarms: cancelAlarms,
          clearConfirmations: clearConfirmations,
          deleting: deleting ?? DeletionGuard(),
        );

    test(
      'while a delete-all runs it registers nothing and wipes nothing',
      () async {
        final result = await build(deleting: DeletionGuard()..begin())(
          const NoParams(),
        );

        expect(result.failureOrNull, const CancelledFailure());
        verifyNever(() => registerDevice(any()));
        verifyNever(() => repository.clearPairedProfileId());
        verifyNever(() => cancelAlarms(any()));
      },
    );

    test(
      'register → clear the paired id → cancel all rings → wipe → cancel again',
      () async {
        when(() => registerDevice(any()))
            .thenAnswer((_) async => const Ok(tParentSession));
        when(() => repository.clearPairedProfileId())
            .thenAnswer((_) async => const Ok(null));

        expect((await build()(const NoParams())).isSuccess, isTrue);
        verifyInOrder([
          () => registerDevice(DeviceRole.parent),
          () => repository.clearPairedProfileId(),
          () => cancelAlarms(const NoParams()),
          () => clearLocal(const NoParams()),
          () => cancelAlarms(const NoParams()),
        ]);
      },
    );

    test(
      'cancel → wipe the copy → wipe outbox and confirmations → cancel again',
      () async {
        when(() => registerDevice(any()))
            .thenAnswer((_) async => const Ok(tParentSession));
        when(() => repository.clearPairedProfileId())
            .thenAnswer((_) async => const Ok(null));

        expect((await build()(const NoParams())).isSuccess, isTrue);
        verifyInOrder([
          () => cancelAlarms(const NoParams()),
          () => clearLocal(const NoParams()),
          () => clearConfirmations(const NoParams()),
          () => cancelAlarms(const NoParams()),
        ]);
      },
    );

    test(
      'a failed confirmation wipe is logged and the reset still succeeds',
      () async {
        when(() => registerDevice(any()))
            .thenAnswer((_) async => const Ok(tParentSession));
        when(() => repository.clearPairedProfileId())
            .thenAnswer((_) async => const Ok(null));
        when(() => clearConfirmations(any()))
            .thenAnswer((_) async => const Err(CacheFailure()));

        expect((await build()(const NoParams())).isSuccess, isTrue);
        verify(() => cancelAlarms(const NoParams())).called(2);
      },
    );

    test('a failed registration wipes no confirmation', () async {
      when(() => registerDevice(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));

      expect((await build()(const NoParams())).isFailure, isTrue);
      verifyNever(() => clearConfirmations(any()));
    });

    test('a failed wipe still cancels every ring again afterwards', () async {
      when(() => registerDevice(any()))
          .thenAnswer((_) async => const Ok(tParentSession));
      when(() => repository.clearPairedProfileId())
          .thenAnswer((_) async => const Ok(null));
      when(() => clearLocal(any()))
          .thenAnswer((_) async => const Err(CacheFailure()));

      expect((await build()(const NoParams())).isSuccess, isTrue);
      verify(() => cancelAlarms(const NoParams())).called(2);
    });

    test('a failed alarm cancel is logged and the reset goes on', () async {
      when(() => registerDevice(any()))
          .thenAnswer((_) async => const Ok(tParentSession));
      when(() => repository.clearPairedProfileId())
          .thenAnswer((_) async => const Ok(null));
      when(() => cancelAlarms(any()))
          .thenAnswer((_) async => const Err(CacheFailure()));

      expect((await build()(const NoParams())).isSuccess, isTrue);
      verify(() => clearLocal(const NoParams())).called(1);
    });

    test('a failed registration cancels no ring', () async {
      when(() => registerDevice(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));

      expect((await build()(const NoParams())).isFailure, isTrue);
      verifyNever(() => cancelAlarms(any()));
    });

    test('registers again as a parent, then clears the paired id', () async {
      when(() => registerDevice(any()))
          .thenAnswer((_) async => const Ok(tParentSession));
      when(() => repository.clearPairedProfileId())
          .thenAnswer((_) async => const Ok(null));

      expect((await build()(const NoParams())).isSuccess, isTrue);
      verifyInOrder([
        () => registerDevice(DeviceRole.parent),
        () => repository.clearPairedProfileId(),
      ]);
    });

    test('register → clear the paired id → wipe the local copy', () async {
      when(() => registerDevice(any()))
          .thenAnswer((_) async => const Ok(tParentSession));
      when(() => repository.clearPairedProfileId())
          .thenAnswer((_) async => const Ok(null));

      expect((await build()(const NoParams())).isSuccess, isTrue);
      verifyInOrder([
        () => registerDevice(DeviceRole.parent),
        () => repository.clearPairedProfileId(),
        () => clearLocal(const NoParams()),
      ]);
    });

    test(
      'a failed wipe is logged, not fatal: the id is still cleared',
      () async {
        when(() => registerDevice(any()))
            .thenAnswer((_) async => const Ok(tParentSession));
        when(() => repository.clearPairedProfileId())
            .thenAnswer((_) async => const Ok(null));
        when(() => clearLocal(any()))
            .thenAnswer((_) async => const Err(CacheFailure()));

        expect((await build()(const NoParams())).isSuccess, isTrue);
        verify(() => repository.clearPairedProfileId()).called(1);
      },
    );

    test(
      'a failed registration fails, wipes nothing and keeps the paired id',
      () async {
        when(() => registerDevice(any()))
            .thenAnswer((_) async => const Err(NetworkFailure()));

        expect(
          (await build()(const NoParams())).failureOrNull,
          const NetworkFailure(),
        );
        verifyNever(() => clearLocal(any()));
        verifyNever(() => repository.clearPairedProfileId());
      },
    );

    test('a failed cache clear still counts as recovered', () async {
      when(() => registerDevice(any()))
          .thenAnswer((_) async => const Ok(tParentSession));
      when(() => repository.clearPairedProfileId())
          .thenAnswer((_) async => const Err(CacheFailure()));

      expect((await build()(const NoParams())).isSuccess, isTrue);
    });
  });

  test('UnlinkParent passes the profile id to the repository', () async {
    final parents = MockParentsRepository();
    when(() => parents.unlinkParent(any()))
        .thenAnswer((_) async => const Ok(null));

    expect((await UnlinkParent(parents)('01JPROFILEA')).isSuccess, isTrue);
    verify(() => parents.unlinkParent('01JPROFILEA')).called(1);
  });
}
