import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/lifecycle/deletion_guard.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/settings/data/repositories/prefs_language_repository.dart';
import 'package:app/src/features/settings/domain/entities/app_language.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/settings/domain/usecases/delete_all_data.dart';
import 'package:app/src/features/settings/domain/usecases/start_over_unpaired.dart';
import 'package:app/src/features/settings/domain/usecases/wipe_local_device.dart';
import 'package:app/src/features/settings/presentation/bloc/delete_all_bloc.dart';
import 'package:app/src/features/settings/presentation/bloc/language_cubit.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/alarm_fakes.dart';
import '../../helpers/escalation_fakes.dart';
import '../../helpers/mocks.dart';
import '../../helpers/settings_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(registerFallbacks);

  group('AppLanguage + PrefsLanguageRepository', () {
    test('wire names round-trip; unknown or missing → device', () {
      for (final language in AppLanguage.values) {
        expect(AppLanguage.fromWireName(language.wireName), language);
      }
      expect(AppLanguage.fromWireName(null), AppLanguage.device);
      expect(AppLanguage.fromWireName('fr'), AppLanguage.device);
      expect(AppLanguage.device.languageCode, isNull);
      expect(AppLanguage.en.languageCode, 'en');
    });

    test('device by default; a saved choice is read back; an unknown stored value is device', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repository = PrefsLanguageRepository(prefs);
      expect(repository.read(), AppLanguage.device);

      expect(await repository.save(AppLanguage.en), isA<Ok<void>>());
      expect(prefs.getString('app_language'), 'en');
      expect(PrefsLanguageRepository(prefs).read(), AppLanguage.en);

      await prefs.setString('app_language', 'klingon');
      expect(repository.read(), AppLanguage.device);
    });

    test('the cubit starts from storage, applies a pick at once, stores it, and resets in memory', () async {
      final repository = FakeLanguageRepository(AppLanguage.ar);
      final cubit = LanguageCubit(repository);
      expect(cubit.state, AppLanguage.ar);

      await cubit.select(AppLanguage.en);
      expect(cubit.state, AppLanguage.en);
      expect(repository.saved, [AppLanguage.en]);

      cubit.resetToDevice();
      expect(cubit.state, AppLanguage.device);
      expect(repository.saved, [AppLanguage.en]);
      await cubit.close();
    });
  });

  group('DeleteAllData', () {
    late MockDeviceRepository devices;
    late MockWipeLocalDevice wipe;

    setUp(() {
      devices = MockDeviceRepository();
      wipe = MockWipeLocalDevice();
      when(() => wipe(any())).thenAnswer((_) async => const Ok(null));
    });

    test('204 wipes the phone for the role', () async {
      when(() => devices.deleteRemote())
          .thenAnswer((_) async => const Ok(null));
      expect(
        await DeleteAllData(
          devices: devices,
          wipe: wipe,
          guard: DeletionGuard(),
        )(DeviceRole.parent),
        isA<Ok<void>>(),
      );
      verify(() => wipe(DeviceRole.parent)).called(1);
    });

    test('401 (token already gone) also wipes', () async {
      when(() => devices.deleteRemote())
          .thenAnswer((_) async => const Err(AuthFailure()));
      expect(
        await DeleteAllData(
          devices: devices,
          wipe: wipe,
          guard: DeletionGuard(),
        )(DeviceRole.follower),
        isA<Ok<void>>(),
      );
      verify(() => wipe(DeviceRole.follower)).called(1);
    });

    test(
      'the deletion guard is up during the server call and the wipe, then down',
      () async {
        final guard = DeletionGuard();
        final seen = <bool>[];
        when(() => devices.deleteRemote()).thenAnswer((_) async {
          seen.add(guard.isActive);
          return const Ok(null);
        });
        when(() => wipe(any())).thenAnswer((_) async {
          seen.add(guard.isActive);
          return const Ok(null);
        });
        await DeleteAllData(devices: devices, wipe: wipe, guard: guard)(
          DeviceRole.parent,
        );
        expect(seen, [true, true]);
        expect(guard.isActive, isFalse);
      },
    );

    test(
      'no network or a server error wipes nothing and returns the failure',
      () async {
        for (final failure in const <Failure>[
          NetworkFailure(),
          ServerFailure(),
          NotFoundFailure(),
        ]) {
          when(() => devices.deleteRemote())
              .thenAnswer((_) async => Err(failure));
          expect(
            (await DeleteAllData(
              devices: devices,
              wipe: wipe,
              guard: DeletionGuard(),
            )(DeviceRole.parent)).failureOrNull,
            failure,
          );
        }
        verifyNever(() => wipe(any()));
      },
    );
  });

  group('StartOverUnpaired (back from the unpaired QR)', () {
    late MockDeviceRepository devices;
    late MockWipeLocalDevice wipe;

    setUp(() {
      devices = MockDeviceRepository();
      wipe = MockWipeLocalDevice();
      when(() => wipe(any())).thenAnswer((_) async => const Ok(null));
    });

    test(
      'deletes the device on the API, then wipes the parent phone',
      () async {
        when(() => devices.deleteRemote())
            .thenAnswer((_) async => const Ok(null));
        expect(
          await StartOverUnpaired(
            devices: devices,
            wipe: wipe,
            guard: DeletionGuard(),
            languages: FakeLanguageRepository(),
          )(const NoParams()),
          isA<Ok<void>>(),
        );
        verify(() => devices.deleteRemote()).called(1);
        verify(() => wipe(DeviceRole.parent)).called(1);
      },
    );

    test(
      'offline or a server error still wipes: going back never gets stuck',
      () async {
        for (final failure in const <Failure>[
          NetworkFailure(),
          ServerFailure(),
        ]) {
          when(() => devices.deleteRemote())
              .thenAnswer((_) async => Err(failure));
          expect(
            await StartOverUnpaired(
              devices: devices,
              wipe: wipe,
              guard: DeletionGuard(),
              languages: FakeLanguageRepository(),
            )(const NoParams()),
            isA<Ok<void>>(),
          );
        }
        verify(() => wipe(DeviceRole.parent)).called(2);
      },
    );

    test(
      'the deletion guard is up during the call and the wipe, then down',
      () async {
        final guard = DeletionGuard();
        final seen = <bool>[];
        when(() => devices.deleteRemote()).thenAnswer((_) async {
          seen.add(guard.isActive);
          return const Err(NetworkFailure());
        });
        when(() => wipe(any())).thenAnswer((_) async {
          seen.add(guard.isActive);
          return const Ok(null);
        });
        await StartOverUnpaired(
          devices: devices,
          wipe: wipe,
          guard: guard,
          languages: FakeLanguageRepository(),
        )(const NoParams());
        expect(seen, [true, true]);
        expect(guard.isActive, isFalse);
      },
    );

    test('keeps the language picked on the mode choice: the wipe erases it, going back restores it', () async {
      final languages = FakeLanguageRepository(AppLanguage.ar);
      when(() => devices.deleteRemote())
          .thenAnswer((_) async => const Ok(null));
      when(() => wipe(any())).thenAnswer((_) async {
        languages.stored = AppLanguage.device;
        return const Ok(null);
      });
      await StartOverUnpaired(
        devices: devices,
        wipe: wipe,
        guard: DeletionGuard(),
        languages: languages,
      )(const NoParams());
      expect(languages.read(), AppLanguage.ar);
    });
  });

  group('WipeLocalDevice', () {
    late List<String> calls;
    late MockPushTokenProvider pushTokens;
    late MockCancelAllAlarms cancelAlarms;
    late FakeMissedDoseNotifications notifications;
    late MockClearLocalParentCopy clearLocal;
    late MockClearLocalConfirmations clearConfirmations;
    late MockDeviceRepository devices;

    setUp(() {
      calls = [];
      pushTokens = MockPushTokenProvider();
      when(() => pushTokens.stop()).thenAnswer((_) async => calls.add('stop'));
      cancelAlarms = MockCancelAllAlarms();
      when(() => cancelAlarms(any())).thenAnswer((_) async {
        calls.add('cancelAlarms');
        return const Ok(null);
      });
      notifications = FakeMissedDoseNotifications();
      clearLocal = MockClearLocalParentCopy();
      when(() => clearLocal(any())).thenAnswer((_) async {
        calls.add('clearLocal');
        return const Ok(null);
      });
      clearConfirmations = MockClearLocalConfirmations();
      when(() => clearConfirmations(any())).thenAnswer((_) async {
        calls.add('clearConfirmations');
        return const Ok(null);
      });
      devices = MockDeviceRepository();
      when(() => devices.wipeIdentity()).thenAnswer((_) async {
        calls.add('wipeIdentity');
        return const Ok(null);
      });
    });

    WipeLocalDevice build({bool android = true}) => WipeLocalDevice(
      pushTokens: pushTokens,
      cancelAlarms: cancelAlarms,
      notifications: notifications,
      isAndroid: () => android,
      clearLocal: clearLocal,
      clearConfirmations: clearConfirmations,
      devices: devices,
    );

    test('parent: stop push, cancel alarms, wipe copy, outbox, cancel again, identity', () async {
      await build()(DeviceRole.parent);
      expect(calls, [
        'stop',
        'cancelAlarms',
        'clearLocal',
        'clearConfirmations',
        'cancelAlarms',
        'wipeIdentity',
      ]);
      expect(notifications.cancelAllCalls, 0);
    });

    test(
      'Android follower: cancels the notifications, never the alarms',
      () async {
        await build()(DeviceRole.follower);
        expect(calls, [
          'stop',
          'clearLocal',
          'clearConfirmations',
          'wipeIdentity',
        ]);
        expect(notifications.cancelAllCalls, 1);
      },
    );

    test('iOS follower: no notification cancel', () async {
      await build(android: false)(DeviceRole.follower);
      expect(notifications.cancelAllCalls, 0);
      expect(calls.last, 'wipeIdentity');
    });

    test('a failing or throwing step is logged and the wipe goes on', () async {
      when(() => pushTokens.stop()).thenThrow(StateError('boom'));
      when(() => cancelAlarms(any())).thenAnswer((_) async {
        calls.add('cancelAlarms');
        return const Err(UnknownFailure());
      });
      when(() => clearLocal(any())).thenThrow(StateError('boom'));

      expect(await build()(DeviceRole.parent), isA<Ok<void>>());
      expect(calls, [
        'cancelAlarms',
        'clearConfirmations',
        'cancelAlarms',
        'wipeIdentity',
      ]);
    });
  });

  group('DeleteAllBloc', () {
    late MockDeleteAllData deleteAll;

    setUp(() => deleteAll = MockDeleteAllData());

    blocTest<DeleteAllBloc, DeleteAllState>(
      'success: in progress → done',
      setUp: () =>
          when(() => deleteAll(any())).thenAnswer((_) async => const Ok(null)),
      build: () => DeleteAllBloc(deleteAll: deleteAll, role: DeviceRole.parent),
      act: (bloc) => bloc.add(const DeleteAllConfirmed()),
      expect: () => const [
        DeleteAllState(DeleteAllStatus.inProgress),
        DeleteAllState(DeleteAllStatus.done),
      ],
      verify: (_) => verify(() => deleteAll(DeviceRole.parent)).called(1),
    );

    blocTest<DeleteAllBloc, DeleteAllState>(
      'no network → offline',
      setUp: () =>
          when(() => deleteAll(any()))
              .thenAnswer((_) async => const Err(NetworkFailure())),
      build: () =>
          DeleteAllBloc(deleteAll: deleteAll, role: DeviceRole.follower),
      act: (bloc) => bloc.add(const DeleteAllConfirmed()),
      expect: () => const [
        DeleteAllState(DeleteAllStatus.inProgress),
        DeleteAllState(DeleteAllStatus.offline),
      ],
    );

    blocTest<DeleteAllBloc, DeleteAllState>(
      'a server (or any other) failure → failed; a retry runs again',
      setUp: () =>
          when(() => deleteAll(any()))
              .thenAnswer((_) async => const Err(ServerFailure())),
      build: () =>
          DeleteAllBloc(deleteAll: deleteAll, role: DeviceRole.follower),
      act: (bloc) async {
        bloc.add(const DeleteAllConfirmed());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const DeleteAllConfirmed());
      },
      expect: () => const [
        DeleteAllState(DeleteAllStatus.inProgress),
        DeleteAllState(DeleteAllStatus.failed),
        DeleteAllState(DeleteAllStatus.inProgress),
        DeleteAllState(DeleteAllStatus.failed),
      ],
      verify: (_) => verify(() => deleteAll(DeviceRole.follower)).called(2),
    );

    blocTest<DeleteAllBloc, DeleteAllState>(
      'a second confirm while one runs is dropped',
      setUp: () => when(() => deleteAll(any())).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return const Ok(null);
      }),
      build: () => DeleteAllBloc(deleteAll: deleteAll, role: DeviceRole.parent),
      act: (bloc) => bloc
        ..add(const DeleteAllConfirmed())
        ..add(const DeleteAllConfirmed()),
      wait: const Duration(milliseconds: 30),
      expect: () => const [
        DeleteAllState(DeleteAllStatus.inProgress),
        DeleteAllState(DeleteAllStatus.done),
      ],
      verify: (_) => verify(() => deleteAll(DeviceRole.parent)).called(1),
    );
  });
}
