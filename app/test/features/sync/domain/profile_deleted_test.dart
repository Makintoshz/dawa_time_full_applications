import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/sync/domain/entities/profile_deleted_signal.dart';
import 'package:app/src/features/sync/domain/services/profile_deleted_signals.dart';
import 'package:app/src/features/sync/domain/usecases/clear_deleted_profile_data.dart';
import 'package:app/src/features/sync/domain/usecases/forget_deleted_profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/alarm_fakes.dart';
import '../../../helpers/escalation_fakes.dart';
import '../../../helpers/mocks.dart';

void main() {
  setUpAll(registerFallbacks);

  group('ProfileDeletedSignal.tryParse', () {
    test('type profile_deleted with a non-empty string profile_id', () {
      expect(
        ProfileDeletedSignal.tryParse({
          'type': 'profile_deleted',
          'profile_id': '01P',
        }),
        const ProfileDeletedSignal('01P'),
      );
    });

    test('anything else is null', () {
      expect(
        ProfileDeletedSignal.tryParse({'type': 'sync', 'profile_id': '01P'}),
        isNull,
      );
      expect(
        ProfileDeletedSignal.tryParse({'type': 'profile_deleted'}),
        isNull,
      );
      expect(
        ProfileDeletedSignal.tryParse({
          'type': 'profile_deleted',
          'profile_id': '',
        }),
        isNull,
      );
      expect(
        ProfileDeletedSignal.tryParse({
          'type': 'profile_deleted',
          'profile_id': 7,
        }),
        isNull,
      );
      expect(ProfileDeletedSignal.tryParse(const {}), isNull);
    });
  });

  test(
    'ProfileDeletedSignals passes only profile_deleted foreground messages',
    () async {
      final source = FakePushMessageSource();
      addTearDown(source.foreground.close);
      final received = <ProfileDeletedSignal>[];
      final sub = ProfileDeletedSignals(source).stream.listen(received.add);
      addTearDown(sub.cancel);

      source.foreground
        ..add({'type': 'sync', 'profile_id': '01A', 'v': '3'})
        ..add({'type': 'profile_deleted', 'profile_id': '01B'})
        ..add({'type': 'dose_missed', 'profile_id': '01C'});
      await Future<void>.delayed(Duration.zero);

      expect(received, const [ProfileDeletedSignal('01B')]);
    },
  );

  group('ClearDeletedProfileData', () {
    late MockCancelAllAlarms cancel;
    late MockClearLocalParentCopy clearLocal;
    late MockClearLocalConfirmations clearConfirmations;
    late List<String> calls;

    setUp(() {
      calls = [];
      cancel = MockCancelAllAlarms();
      clearLocal = MockClearLocalParentCopy();
      clearConfirmations = MockClearLocalConfirmations();
      when(() => cancel(any())).thenAnswer((_) async {
        calls.add('cancel');
        return const Ok(null);
      });
      when(() => clearLocal(any())).thenAnswer((_) async {
        calls.add('local');
        return const Ok(null);
      });
      when(() => clearConfirmations(any())).thenAnswer((_) async {
        calls.add('confirmations');
        return const Ok(null);
      });
    });

    ClearDeletedProfileData build() => ClearDeletedProfileData(
      cancelAlarms: cancel,
      clearLocal: clearLocal,
      clearConfirmations: clearConfirmations,
    );

    test(
      'cancels alarms, wipes copy + photos and outbox, cancels again',
      () async {
        expect((await build()(const NoParams())).isSuccess, isTrue);
        expect(calls, ['cancel', 'local', 'confirmations', 'cancel']);
      },
    );

    test('a failing or throwing step is logged and the wipe goes on', () async {
      when(() => cancel(any())).thenAnswer((_) async {
        calls.add('cancel');
        return const Err(CacheFailure());
      });
      when(() => clearLocal(any())).thenThrow(StateError('boom'));

      expect((await build()(const NoParams())).isSuccess, isTrue);
      expect(calls, ['cancel', 'confirmations', 'cancel']);
    });
  });

  group('ForgetDeletedProfile', () {
    late MockPairingRepository pairing;
    late MockClearDeletedProfileData clear;
    late List<String> calls;

    setUp(() {
      calls = [];
      pairing = MockPairingRepository();
      clear = MockClearDeletedProfileData();
      when(() => clear(any())).thenAnswer((_) async {
        calls.add('clear');
        return const Ok(null);
      });
    });

    test('clears the paired id first, then the data', () async {
      when(() => pairing.clearPairedProfileId()).thenAnswer((_) async {
        calls.add('id');
        return const Ok(null);
      });

      final result = await ForgetDeletedProfile(
        repository: pairing,
        clearData: clear,
      )(const NoParams());

      expect(result.isSuccess, isTrue);
      expect(calls, ['id', 'clear']);
    });

    test('a failed id clear still wipes the data', () async {
      when(() => pairing.clearPairedProfileId())
          .thenAnswer((_) async => const Err(CacheFailure()));

      await ForgetDeletedProfile(repository: pairing, clearData: clear)(
        const NoParams(),
      );

      expect(calls, ['clear']);
    });
  });
}
