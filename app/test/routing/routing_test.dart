import 'dart:async';

import 'package:app/main.dart';
import 'package:app/src/features/board/presentation/bloc/today_board_bloc.dart';
import 'package:app/src/core/di/injection.dart';
import 'package:app/src/core/network/connectivity_source.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/medicines/domain/usecases/delete_medicine.dart';
import 'package:app/src/features/medicines/domain/usecases/save_medicine.dart';
import 'package:app/src/features/medicines/domain/usecases/set_medicine_paused.dart';
import 'package:app/src/features/medicines/domain/services/photo_picker.dart';
import 'package:app/src/features/medicines/domain/usecases/upload_medicine_photo.dart';
import 'package:app/src/features/medicines/presentation/bloc/medicines_list_bloc.dart';
import 'package:app/src/features/medicines/presentation/pages/medicine_form_page.dart';
import 'package:app/src/features/medicines/presentation/pages/parent_detail_page.dart';
import 'package:app/src/features/escalation/presentation/bloc/notification_permission_bloc.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/onboarding/presentation/bloc/mode_choice_bloc.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_bloc.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_state.dart';
import 'package:app/src/features/onboarding/presentation/pages/mode_choice_page.dart';
import 'package:app/src/features/pairing/domain/services/app_settings_opener.dart';
import 'package:app/src/features/pairing/presentation/bloc/parent_status_bloc.dart';
import 'package:app/src/features/parent_home/presentation/pages/parent_home_page.dart';
import 'package:app/src/features/parents/presentation/bloc/parents_list_bloc.dart';
import 'package:app/src/features/parents/presentation/pages/parents_list_page.dart';
import 'package:app/src/features/sync/presentation/bloc/parent_medicines_bloc.dart';
import 'package:app/src/features/alarms/domain/entities/alarm_slot.dart';
import 'package:app/src/features/alarms/presentation/bloc/alarm_bloc.dart';
import 'package:app/src/features/alarms/presentation/bloc/alarm_permission_bloc.dart';
import 'package:app/src/features/alarms/presentation/pages/alarm_page.dart';
import 'package:app/src/features/battery/presentation/pages/battery_guidance_page.dart';
import 'package:app/src/features/battery/presentation/widgets/battery_guidance.dart';
import 'package:app/src/routing/routing.dart';
import 'package:app/src/features/settings/presentation/bloc/delete_all_bloc.dart';
import 'package:app/src/features/settings/presentation/bloc/language_cubit.dart';
import 'package:app/src/features/settings/presentation/pages/about_page.dart';
import 'package:app/src/features/settings/presentation/pages/follower_settings_page.dart';
import 'package:app/src/features/settings/domain/entities/app_language.dart';
import 'package:app/src/features/settings/domain/services/app_version_source.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../features/alarms/presentation/bloc/alarm_bloc_test.dart' show tSlot;
import '../helpers/alarm_fakes.dart';
import '../helpers/escalation_fakes.dart';
import '../helpers/mocks.dart';
import '../helpers/parent_home_fakes.dart';
import '../helpers/settings_fakes.dart';

void main() {
  group('roleRedirect', () {
    test('no role → mode choice', () {
      expect(
        roleRedirect(role: null, location: Routes.parentsList),
        Routes.modeChoice,
      );
      expect(roleRedirect(role: null, location: Routes.modeChoice), isNull);
    });

    test('follower → parents list, including from the mode choice', () {
      expect(
        roleRedirect(role: DeviceRole.follower, location: Routes.modeChoice),
        Routes.parentsList,
      );
      expect(
        roleRedirect(role: DeviceRole.follower, location: Routes.parentHome),
        Routes.parentsList,
      );
      expect(
        roleRedirect(role: DeviceRole.follower, location: Routes.parentsList),
        isNull,
      );
      expect(
        roleRedirect(
          role: DeviceRole.follower,
          location: '${Routes.parentsList}/01J',
        ),
        isNull,
      );
    });

    test('parent → parent area', () {
      expect(
        roleRedirect(role: DeviceRole.parent, location: Routes.modeChoice),
        Routes.parentHome,
      );
      expect(
        roleRedirect(role: DeviceRole.parent, location: Routes.parentsList),
        Routes.parentHome,
      );
      expect(
        roleRedirect(role: DeviceRole.parent, location: Routes.parentHome),
        isNull,
      );
      expect(
        roleRedirect(role: DeviceRole.parent, location: Routes.parentAlarm),
        isNull,
      );
      expect(
        roleRedirect(role: DeviceRole.follower, location: Routes.parentAlarm),
        Routes.parentsList,
      );
    });
  });

  group('app routing', () {
    late MockStartPushTokenSync startPush;
    late MockRegisterDevice registerDevice;
    late MockGetLinkedParents getLinkedParents;
    late MockGetMedicines getMedicines;
    late FakeLanguageRepository languages;
    late LanguageCubit language;
    late MockDeleteAllData deleteAll;

    setUpAll(() {
      registerFallbacks();
      registerFallbackValue(const NoParams());
    });

    setUp(() {
      startPush = MockStartPushTokenSync();
      registerDevice = MockRegisterDevice();
      when(() => startPush(any())).thenAnswer((_) async => const Ok(null));
      sl.registerFactory<ModeChoiceBloc>(
        () => ModeChoiceBloc(registerDevice: registerDevice),
      );
      languages = FakeLanguageRepository(AppLanguage.ar);
      language = LanguageCubit(languages);
      deleteAll = MockDeleteAllData();
      when(() => deleteAll(any())).thenAnswer((_) async => const Ok(null));
      sl.registerFactoryParam<DeleteAllBloc, DeviceRole, void>(
        (role, _) => DeleteAllBloc(deleteAll: deleteAll, role: role),
      );
      sl.registerSingleton<AppVersionSource>(
        const FakeAppVersionSource('1.2.3'),
      );
      final getPairingState = MockGetParentPairingState();
      when(() => getPairingState(any()))
          .thenAnswer((_) async => const Ok('01JPROFILE'));
      final verify = MockVerifyParentPairing();
      when(() => verify(any())).thenAnswer((_) async => const Ok('01JPROFILE'));
      sl.registerFactory<ParentStatusBloc>(
        () => ParentStatusBloc(
          getState: getPairingState,
          verify: verify,
          recover: MockRecoverReplacedParentDevice(),
          forgetDeleted: MockForgetDeletedProfile(),
        ),
      );
      getLinkedParents = MockGetLinkedParents();
      when(() => getLinkedParents(any())).thenAnswer((_) async => const Ok([]));
      sl.registerFactory<ParentsListBloc>(
        () => ParentsListBloc(
          getLinkedParents: getLinkedParents,
          unlinkParent: MockUnlinkParent(),
        ),
      );
      sl.registerSingleton<ConnectivitySource>(FakeConnectivitySource());
      sl.registerFactory<AlarmPermissionBloc>(permissionBlocFor);
      sl.registerFactory<NotificationPermissionBloc>(permissionBlocWith);
      registerParentHomeFakes();
      final schedule = MockScheduleBackgroundSync();
      when(() => schedule(any())).thenAnswer((_) async => const Ok(null));
      final sendOutbox = MockSendPendingConfirmations();
      when(() => sendOutbox(any())).thenAnswer((_) async => const Ok(null));
      final getLocal = MockGetLocalSnapshot();
      when(() => getLocal(any())).thenAnswer((_) async => const Ok(null));
      final syncSnapshot = MockSyncParentSnapshot();
      when(() => syncSnapshot(any())).thenAnswer((_) async => const Ok(null));
      sl.registerFactory<ParentMedicinesBloc>(
        () => ParentMedicinesBloc(
          getLocal: getLocal,
          sync: syncSnapshot,
          handleSignal: MockHandleSyncSignal(),
          signals: FakeSyncSignalSource(),
          connectivity: FakeConnectivitySource(),
          schedule: schedule,
          sendOutbox: sendOutbox,
        ),
      );
      getMedicines = MockGetMedicines();
      when(() => getMedicines(any()))
          .thenAnswer((_) async => const Ok([tMedicine]));
      sl.registerFactoryParam<MedicinesListBloc, String, void>(
        (profileId, _) =>
            MedicinesListBloc(getMedicines: getMedicines, profileId: profileId),
      );
      final getTodayBoard = MockGetTodayBoard();
      when(() => getTodayBoard(any()))
          .thenAnswer((_) async => const Ok(tEmptyBoard));
      sl.registerFactoryParam<TodayBoardBloc, String, void>(
        (profileId, _) =>
            TodayBoardBloc(getTodayBoard: getTodayBoard, profileId: profileId),
      );
      sl.registerFactory<SaveMedicine>(MockSaveMedicine.new);
      sl.registerFactory<UploadMedicinePhoto>(MockUploadMedicinePhoto.new);
      sl.registerFactory<SetMedicinePaused>(MockSetMedicinePaused.new);
      sl.registerFactory<DeleteMedicine>(MockDeleteMedicine.new);
      sl.registerFactory<PhotoPicker>(MockPhotoPicker.new);
      sl.registerFactory<AppSettingsOpener>(MockAppSettingsOpener.new);
      final stopRing = MockStopRing();
      when(() => stopRing(any())).thenAnswer((_) async => const Ok(null));
      sl.registerFactoryParam<AlarmBloc, AlarmSlot, void>(
        (slot, _) => AlarmBloc(
          slot: slot,
          confirm: MockConfirmSlot(),
          stopRing: stopRing,
          haptics: FakeHaptics(),
          sendOutbox: sendOutbox,
        ),
      );
    });

    tearDown(() async {
      await sl.reset();
      await language.close();
    });

    late AppRouter router;

    Future<SessionBloc> pumpApp(
      WidgetTester tester,
      SessionState initial, {
      Locale locale = const Locale('ar'),
    }) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final session = SessionBloc(
        initial: initial,
        startPushTokenSync: startPush,
      );
      router = AppRouter(session);
      addTearDown(router.dispose);
      addTearDown(session.close);
      await tester.pumpWidget(
        DawaApp(session: session, router: router, language: language),
      );
      await tester.pumpAndSettle();
      return session;
    }

    testWidgets(
      'stored follower session opens the parents list without the mode choice',
      (tester) async {
        await pumpApp(tester, const SessionActive(DeviceRole.follower));

        expect(find.byType(ParentsListPage), findsOneWidget);
        expect(find.byType(ModeChoicePage), findsNothing);
      },
    );

    testWidgets('stored parent session opens the parent area', (tester) async {
      await pumpApp(tester, const SessionActive(DeviceRole.parent));

      expect(find.byType(ParentHomePage), findsOneWidget);
    });

    testWidgets(
      '/parent/alarm with its slot shows the alarm over the parent area; without it «not found»',
      (tester) async {
        await pumpApp(tester, const SessionActive(DeviceRole.parent));

        unawaited(router.router.push<void>(Routes.parentAlarm, extra: tSlot));
        await tester.pumpAndSettle();
        expect(find.byType(AlarmPage), findsOneWidget);
        expect(router.router.state.matchedLocation, Routes.parentAlarm);

        router.router.go(Routes.parentAlarm);
        await tester.pumpAndSettle();
        expect(find.byType(AlarmPage), findsNothing);
        expect(find.text('الصفحة غير موجودة'), findsOneWidget);
      },
    );

    testWidgets(
      '/parent/battery shows the battery guidance; «تم» pops back to the home',
      (tester) async {
        await pumpApp(tester, const SessionActive(DeviceRole.parent));

        unawaited(router.router.push<void>(Routes.parentBattery));
        await tester.pumpAndSettle();
        expect(Routes.parentBattery, '/parent/battery');
        expect(find.byType(BatteryGuidancePage), findsOneWidget);
        expect(router.router.state.matchedLocation, Routes.parentBattery);

        await tester.tap(find.byKey(const Key('battery_done')));
        await tester.pumpAndSettle();
        expect(find.byType(BatteryGuidance), findsNothing);
        expect(find.byKey(const Key('parent_home_settings')), findsOneWidget);
      },
    );

    testWidgets(
      'app root: parent mode clamps text scale 2.0 → 1.3; follower mode keeps 2.0',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await pumpApp(tester, const SessionActive(DeviceRole.parent));
        expect(
          MediaQuery.textScalerOf(tester.element(find.byType(ParentHomePage)))
              .scale(10),
          closeTo(13, 1e-9),
        );

        await pumpApp(tester, const SessionActive(DeviceRole.follower));
        expect(
          MediaQuery.textScalerOf(tester.element(find.byType(ParentsListPage)))
              .scale(10),
          closeTo(20, 1e-9),
        );
      },
    );

    testWidgets(
      'no session shows the mode choice; registering moves to the role area',
      (tester) async {
        when(() => registerDevice(DeviceRole.follower))
            .thenAnswer((_) async => const Ok(tFollowerSession));
        final session = await pumpApp(tester, const SessionUnregistered());

        expect(find.byType(ModeChoicePage), findsOneWidget);
        await tester.tap(find.byKey(const Key('mode_choice_follower')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('mode_choice_confirm_ok')));
        await tester.pumpAndSettle();

        expect(session.state, const SessionActive(DeviceRole.follower));
        expect(find.byType(ParentsListPage), findsOneWidget);
        verify(() => startPush(const NoParams())).called(1);
      },
    );

    testWidgets(
      'device language: English LTR on a French, Arabic or English device',
      (tester) async {
        await language.close();
        languages.stored = AppLanguage.device;
        language = LanguageCubit(languages);
        for (final device in const [Locale('fr'), Locale('ar'), Locale('en')]) {
          await pumpApp(tester, const SessionUnregistered(), locale: device);
          expect(find.text("I'm the follower"), findsOneWidget);
          expect(
            Directionality.of(tester.element(find.text("I'm the follower"))),
            TextDirection.ltr,
          );
        }
      },
    );

    group('follower settings', () {
      testWidgets(
        'the gear opens the follower settings; about shows the name and version',
        (tester) async {
          await pumpApp(tester, const SessionActive(DeviceRole.follower));

          await tester.tap(find.byKey(const Key('parents_list_settings')));
          await tester.pumpAndSettle();
          expect(find.byType(FollowerSettingsPage), findsOneWidget);
          expect(router.router.state.matchedLocation, Routes.followerSettings);
          expect(Routes.followerSettings, '/parents/settings');

          final language = tester
              .getTopLeft(find.byKey(const Key('settings_language')))
              .dy;
          final delete = tester
              .getTopLeft(find.byKey(const Key('delete_all_entry')))
              .dy;
          final about = tester
              .getTopLeft(find.byKey(const Key('settings_about')))
              .dy;
          expect(language < delete && delete < about, isTrue);

          await tester.tap(find.byKey(const Key('settings_about')));
          await tester.pumpAndSettle();
          expect(find.byType(AboutPage), findsOneWidget);
          expect(router.router.state.matchedLocation, Routes.followerAbout);
          expect(find.text('وقت الدواء'), findsWidgets);
          expect(find.text('الإصدار 1.2.3'), findsOneWidget);
        },
      );

      testWidgets('a parent device cannot open the follower settings', (
        tester,
      ) async {
        await pumpApp(tester, const SessionActive(DeviceRole.parent));
        router.router.go(Routes.followerSettings);
        await tester.pumpAndSettle();
        expect(find.byType(FollowerSettingsPage), findsNothing);
        expect(find.byType(ParentHomePage), findsOneWidget);
      });

      testWidgets(
        'device language is the default; Arabic applies at once and after a restart',
        (tester) async {
          await language.close();
          languages.stored = AppLanguage.device;
          language = LanguageCubit(languages);
          await pumpApp(tester, const SessionActive(DeviceRole.follower));
          await tester.tap(find.byKey(const Key('parents_list_settings')));
          await tester.pumpAndSettle();
          expect(find.text('Device language'), findsOneWidget);
          expect(
            Directionality.of(
              tester.element(find.byType(FollowerSettingsPage)),
            ),
            TextDirection.ltr,
          );

          await tester.tap(find.byKey(const Key('settings_language')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('language_selected_device')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('language_option_ar')));
          await tester.pumpAndSettle();

          expect(find.text('الإعدادات'), findsOneWidget);
          expect(find.text('حذف بياناتي والبدء من جديد'), findsOneWidget);
          expect(
            Directionality.of(
              tester.element(find.byType(FollowerSettingsPage)),
            ),
            TextDirection.rtl,
          );
          expect(languages.saved, [AppLanguage.ar]);

          await language.close();
          language = LanguageCubit(languages);
          await pumpApp(tester, const SessionActive(DeviceRole.follower));
          expect(find.text('الوالدين'), findsWidgets);
        },
      );

      testWidgets('device language on an Arabic device shows English LTR', (
        tester,
      ) async {
        await language.close();
        languages.stored = AppLanguage.device;
        language = LanguageCubit(languages);
        await pumpApp(tester, const SessionActive(DeviceRole.follower));
        expect(
          Directionality.of(tester.element(find.byType(ParentsListPage))),
          TextDirection.ltr,
        );
      });

      testWidgets(
        'a confirmed delete-all returns to the mode choice with the device language',
        (tester) async {
          language = LanguageCubit(FakeLanguageRepository(AppLanguage.en));
          final session = await pumpApp(
            tester,
            const SessionActive(DeviceRole.follower),
          );
          unawaited(router.router.push<void>(Routes.followerSettings));
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('delete_all_entry')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('delete_all_confirm')));
          await tester.pumpAndSettle();

          verify(() => deleteAll(DeviceRole.follower)).called(1);
          expect(session.state, const SessionUnregistered());
          expect(language.state, AppLanguage.device);
          expect(find.byType(ModeChoicePage), findsOneWidget);
        },
      );
    });

    group('follower medicines', () {
      testWidgets('card tap → parent detail → new and edit forms', (
        tester,
      ) async {
        when(() => getLinkedParents(any()))
            .thenAnswer((_) async => const Ok([tParentA]));
        await pumpApp(tester, const SessionActive(DeviceRole.follower));

        await tester.tap(find.byKey(Key('parent_card_open_${tParentA.id}')));
        await tester.pumpAndSettle();
        expect(find.byType(ParentDetailPage), findsOneWidget);
        expect(find.widgetWithText(AppBar, 'الوالدة'), findsOneWidget);
        expect(
          router.router.state.matchedLocation,
          Routes.parentDetail(tParentA.id),
        );
        verify(() => getMedicines(tParentA.id)).called(1);
        expect(find.byKey(const Key('board_empty')), findsOneWidget);

        await tester.tap(find.byKey(const Key('segment_medicines')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('medicines_add')));
        await tester.pumpAndSettle();
        expect(find.byType(MedicineFormPage), findsOneWidget);
        expect(find.text('دواء جديد'), findsOneWidget);

        router.router.pop();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('medicine_card_${tMedicine.id}')));
        await tester.pumpAndSettle();
        expect(find.text('تعديل الدواء'), findsOneWidget);
        expect(
          router.router.state.matchedLocation,
          Routes.medicineEdit(tParentA.id, tMedicine.id),
        );
        expect(
          find.widgetWithText(TextFormField, 'دواء الضغط'),
          findsOneWidget,
        );
      });

      testWidgets('detail or edit without its extra shows «not found»', (
        tester,
      ) async {
        await pumpApp(tester, const SessionActive(DeviceRole.follower));

        router.router.go(Routes.medicineEdit(tParentA.id, tMedicine.id));
        await tester.pumpAndSettle();
        expect(find.byType(MedicineFormPage), findsNothing);
        expect(find.text('الصفحة غير موجودة'), findsOneWidget);

        router.router.go(Routes.parentDetail(tParentA.id));
        await tester.pumpAndSettle();
        expect(find.byType(ParentDetailPage), findsNothing);
        expect(find.text('الصفحة غير موجودة'), findsOneWidget);

        router.router.go(Routes.medicineNew(tParentA.id));
        await tester.pumpAndSettle();
        expect(find.byType(MedicineFormPage), findsOneWidget);
        expect(
          GoRouter.of(tester.element(find.byType(MedicineFormPage)))
              .state
              .pathParameters['profileId'],
          tParentA.id,
        );
      });
    });
  });
}
