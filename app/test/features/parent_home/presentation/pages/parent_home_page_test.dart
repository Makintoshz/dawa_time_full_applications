import 'dart:async';

import 'package:app/main.dart';
import 'package:app/src/features/settings/presentation/bloc/delete_all_bloc.dart';
import 'package:app/src/features/settings/presentation/bloc/language_cubit.dart';
import 'package:app/src/features/sync/domain/entities/profile_deleted_signal.dart';
import 'package:app/src/core/constants/colors.dart';
import 'package:app/src/core/di/injection.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/alarm/platform_info.dart';
import 'package:app/src/core/widgets/pill_placeholder.dart';
import 'package:app/src/features/alarms/domain/entities/alarm_slot.dart';
import 'package:app/src/features/alarms/domain/entities/parent_doses.dart';
import 'package:app/src/features/alarms/domain/services/slot_planner.dart';
import 'package:app/src/features/alarms/presentation/bloc/alarm_bloc.dart';
import 'package:app/src/features/alarms/presentation/pages/alarm_page.dart';
import 'package:app/src/features/battery/presentation/bloc/battery_first_run_bloc.dart';
import 'package:app/src/features/battery/presentation/widgets/battery_guidance.dart';
import 'package:app/src/core/alarm/alarm_ring_id.dart';
import 'package:app/src/features/alarms/domain/entities/dose_slot.dart';
import 'package:app/src/features/sync/domain/entities/parent_snapshot.dart'
    show ParentSnapshot;
import 'package:timezone/timezone.dart' as tz;
import 'package:app/src/features/medicines/domain/entities/calendar_date.dart';
import 'package:app/src/features/medicines/domain/entities/medicine.dart';
import 'package:app/src/core/alarm/alarm_permission.dart';
import 'package:app/src/features/alarms/presentation/bloc/alarm_permission_bloc.dart';
import 'package:app/src/features/alarms/presentation/widgets/permission_step.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/parent_home/presentation/pages/parent_home_page.dart';
import 'package:app/src/localization/localization.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_bloc.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_state.dart';
import 'package:app/src/features/pairing/domain/services/screen_awake.dart';
import 'package:app/src/features/pairing/presentation/bloc/parent_status_bloc.dart';
import 'package:app/src/features/pairing/presentation/bloc/qr_panel_bloc.dart';
import 'package:app/src/features/pairing/presentation/pages/qr_panel_page.dart';
import 'package:app/src/features/pairing/presentation/widgets/qr_panel.dart';
import 'package:app/src/features/onboarding/presentation/bloc/mode_choice_bloc.dart';
import 'package:app/src/features/onboarding/presentation/pages/mode_choice_page.dart';
import 'package:app/src/features/settings/presentation/bloc/start_over_cubit.dart';
import 'package:app/src/features/settings/presentation/pages/parent_settings_page.dart';
import 'package:app/src/features/sync/domain/entities/parent_snapshot.dart';
import 'package:app/src/features/sync/presentation/bloc/parent_medicines_bloc.dart';
import 'package:app/src/routing/routing.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/alarm_data.dart';
import '../../../../helpers/alarm_fakes.dart';
import '../../../../helpers/mocks.dart';
import '../../../../helpers/parent_home_fakes.dart';
import '../../../../helpers/pump_app.dart';
import '../../../../helpers/settings_fakes.dart';

import 'package:app/src/features/settings/domain/entities/app_language.dart';

class _MockQrPanelBloc extends MockBloc<QrPanelEvent, QrPanelState>
    implements QrPanelBloc {}

final tNow7 = DateTime.utc(2026, 12, 7, 4);
final tNow9 = DateTime.utc(2026, 12, 7, 6);
const tPhotoPaths = {tPhotoId: '/support/photos/$tPhotoId.jpg'};
final tHomeMedicines = <Medicine>[
  alarmMedicine(
    'm1',
    name: 'دواء الضغط',
    times: const ['08:00'],
    photoId: tPhotoId,
  ),
  alarmMedicine('m2', name: 'دواء السكر', times: const ['14:00']),
  alarmMedicine('m3', name: 'دواء القلب', times: const ['20:00']),
];

tz.Location get _riyadh {
  ensureTimeZoneData();
  return tz.getLocation('Asia/Riyadh');
}

List<DoseSlot> get tHomeSlots => [
  for (final slot in SlotPlanner.slots(
    alarmSnapshot(tHomeMedicines),
    _riyadh,
    tNow7,
  ))
    if (!slot.scheduledAt.isBefore(DateTime.utc(2026, 12, 6, 21))) slot,
];

ParentDoses homeAt(
  DateTime now, {
  Set<String> confirmed = const {},
  Map<String, String> photoPaths = tPhotoPaths,
  ParentSnapshot? snapshot,
  List<String> extraTimes = const [],
}) {
  final copy =
      snapshot ??
      alarmSnapshot([
        ...tHomeMedicines,
        if (extraTimes.isNotEmpty)
          alarmMedicine('mx', name: 'دواء إضافي', times: extraTimes),
      ]);
  return SlotPlanner.home(
    SlotPlanner.slots(copy, _riyadh, now),
    confirmed: confirmed,
    now: now,
    location: _riyadh,
    photoPaths: photoPaths,
  );
}

Key rowKey(int hour) =>
    Key('parent_slot_${utcIso(DateTime.utc(2026, 12, 7, hour - 3))}');

void main() {
  late MockGetParentPairingState getState;
  late MockVerifyParentPairing verifyPairing;
  late MockRecoverReplacedParentDevice recover;
  late MockScreenAwake screenAwake;
  late _MockQrPanelBloc qrBloc;
  late MockGetLocalSnapshot getLocal;
  late MockSyncParentSnapshot syncSnapshot;
  late MockHandleSyncSignal handleSignal;
  late FakeSyncSignalSource signals;
  late MockScheduleBackgroundSync schedule;
  late FakeAlarmPermissionService permissions;
  late ParentHomeFakes home;
  late MockConfirmSlot confirm;
  late MockStopRing stopRing;
  late MockForgetDeletedProfile forgetDeleted;
  late StreamController<ProfileDeletedSignal> deletions;
  late LanguageCubit language;
  late MockStartOverUnpaired startOver;

  setUpAll(() {
    registerFallbacks();
    registerFallbackValue((
      slot: AlarmSlot.late(slot: tHomeSlots.first),
      takenAt: DateTime.utc(2026),
    ));
  });

  setUp(() {
    getState = MockGetParentPairingState();
    verifyPairing = MockVerifyParentPairing();
    recover = MockRecoverReplacedParentDevice();
    when(() => verifyPairing(any()))
        .thenAnswer((_) async => const Ok('01JPROFILE'));
    when(() => recover(any())).thenAnswer((_) async => const Ok(null));
    screenAwake = MockScreenAwake();
    qrBloc = _MockQrPanelBloc();
    when(() => screenAwake.enable()).thenAnswer((_) async {});
    when(() => screenAwake.disable()).thenAnswer((_) async {});
    when(() => qrBloc.state).thenReturn(
      QrPanelShowing(
        code: tPairingCode,
        refreshIn: const Duration(minutes: 4, seconds: 30),
      ),
    );
    forgetDeleted = MockForgetDeletedProfile();
    when(() => forgetDeleted(any())).thenAnswer((_) async => const Ok(null));
    deletions = StreamController<ProfileDeletedSignal>.broadcast();
    language = languageCubitWith(AppLanguage.ar);
    sl.registerFactory<ParentStatusBloc>(
      () => ParentStatusBloc(
        getState: getState,
        verify: verifyPairing,
        recover: recover,
        forgetDeleted: forgetDeleted,
        profileDeleted: deletions.stream,
      ),
    );
    sl.registerFactoryParam<DeleteAllBloc, DeviceRole, void>(
      (role, _) => DeleteAllBloc(deleteAll: MockDeleteAllData(), role: role),
    );
    startOver = MockStartOverUnpaired();
    when(() => startOver(any())).thenAnswer((_) async => const Ok(null));
    sl.registerFactory<StartOverCubit>(() => StartOverCubit(startOver));
    sl.registerFactory<QrPanelBloc>(() => qrBloc);
    sl.registerSingleton<ScreenAwake>(screenAwake);
    permissions = FakeAlarmPermissionService();
    sl.registerFactory<AlarmPermissionBloc>(
      () => permissionBlocFor(permissions),
    );
    getLocal = MockGetLocalSnapshot();
    syncSnapshot = MockSyncParentSnapshot();
    handleSignal = MockHandleSyncSignal();
    signals = FakeSyncSignalSource();
    schedule = MockScheduleBackgroundSync();
    when(() => schedule(any())).thenAnswer((_) async => const Ok(null));
    final sendOutbox = MockSendPendingConfirmations();
    when(() => sendOutbox(any())).thenAnswer((_) async => const Ok(null));
    home = registerParentHomeFakes(clock: () => tNow7);
    confirm = MockConfirmSlot();
    when(() => confirm(any())).thenAnswer((_) async => const Ok(null));
    stopRing = MockStopRing();
    when(() => stopRing(any())).thenAnswer((_) async => const Ok(null));
    sl.registerFactoryParam<AlarmBloc, AlarmSlot, void>(
      (slot, _) => AlarmBloc(
        slot: slot,
        confirm: confirm,
        stopRing: stopRing,
        haptics: FakeHaptics(),
        sendOutbox: sendOutbox,
        clock: () => tNow9,
      ),
    );
    when(() => getLocal(any())).thenAnswer((_) async => const Ok(null));
    when(() => syncSnapshot(any())).thenAnswer((_) async => const Ok(null));
    when(() => handleSignal(any())).thenAnswer((_) async => const Ok(null));
    sl.registerFactory<ParentMedicinesBloc>(
      () => ParentMedicinesBloc(
        getLocal: getLocal,
        sync: syncSnapshot,
        handleSignal: handleSignal,
        signals: signals,
        connectivity: FakeConnectivitySource(),
        schedule: schedule,
        sendOutbox: sendOutbox,
      ),
    );
  });

  tearDown(() async {
    await sl.reset();
    await deletions.close();
    await language.close();
  });

  Future<void> pumpParentApp(WidgetTester tester) async {
    final session = SessionBloc(
      initial: const SessionActive(DeviceRole.parent),
      startPushTokenSync: MockStartPushTokenSync(),
    );
    final router = AppRouter(session);
    addTearDown(router.dispose);
    addTearDown(session.close);
    await tester.pumpWidget(
      DawaApp(session: session, router: router, language: language),
    );
    await tester.pumpAndSettle();
  }

  group('alarm permission step', () {
    testWidgets(
      'a missing permission shows the step instead of the QR, one reason and «اسمح» each',
      (tester) async {
        when(() => getState(any())).thenAnswer((_) async => const Ok(null));
        permissions.missingNow = [
          AlarmPermission.exactAlarm,
          AlarmPermission.fullScreen,
        ];
        await pumpParentApp(tester);

        expect(find.byType(PermissionStep), findsOneWidget);
        expect(find.byType(QrPanel), findsNothing);
        expect(find.text('نحتاج إذنك عشان المنبه يرن'), findsOneWidget);
        expect(find.text('عشان المنبه يرن في وقته بالضبط.'), findsOneWidget);
        expect(find.text('عشان المنبه يطلع على الشاشة كاملة.'), findsOneWidget);
        expect(find.text('اسمح'), findsNWidgets(2));
        expect(
          tester
              .getSize(find.byKey(const Key('permission_allow_exactAlarm')))
              .height,
          greaterThanOrEqualTo(96),
        );
      },
    );

    testWidgets(
      '«اسمح» requests that permission; granted on resume shows the QR',
      (tester) async {
        when(() => getState(any())).thenAnswer((_) async => const Ok(null));
        permissions.missingNow = [
          AlarmPermission.notification,
          AlarmPermission.exactAlarm,
        ];
        await pumpParentApp(tester);

        await tester.tap(find.byKey(const Key('permission_allow_exactAlarm')));
        await tester.pumpAndSettle();
        expect(permissions.requested, [AlarmPermission.exactAlarm]);
        expect(find.byType(PermissionStep), findsOneWidget);

        permissions.missingNow = [];
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        expect(find.byType(PermissionStep), findsNothing);
        expect(find.byType(QrPanel), findsOneWidget);
      },
    );

    testWidgets(
      'paired with every permission granted shows home; revoked shows the step on resume',
      (tester) async {
        when(() => getState(any()))
            .thenAnswer((_) async => const Ok('01JPROFILE'));
        await pumpParentApp(tester);
        expect(find.byKey(const Key('parent_home_settings')), findsOneWidget);

        permissions.missingNow = [AlarmPermission.notification];
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        expect(find.byType(PermissionStep), findsOneWidget);
        expect(find.text('عشان يطلع لك تنبيه وقت الدواء.'), findsOneWidget);
      },
    );

    testWidgets('an injected permission bloc is used', (tester) async {
      when(() => getState(any())).thenAnswer((_) async => const Ok(null));
      final service = FakeAlarmPermissionService([AlarmPermission.alarmKit]);
      tester.platformDispatcher.localesTestValue = const [Locale('ar')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ParentHomePage(permissionBloc: permissionBlocFor(service)),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('permission_reason_alarmKit')),
        findsOneWidget,
      );
    });
  });

  testWidgets(
    'unpaired (or offline with no cached id): the QR with only a way back',
    (tester) async {
      when(() => getState(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
      await pumpParentApp(tester);

      expect(find.byType(QrPanel), findsOneWidget);
      expect(find.byKey(const Key('parent_home_settings')), findsNothing);
      expect(find.text('رجوع'), findsOneWidget);
      expect(find.byKey(const Key('language_toggle')), findsNothing);
      expect(
        tester.getSize(find.byKey(const Key('unpaired_back'))).height,
        greaterThanOrEqualTo(96),
      );
    },
  );

  testWidgets(
    'unpaired back: cancel stays on the QR; confirm starts over and opens the mode choice',
    (tester) async {
      when(() => getState(any())).thenAnswer((_) async => const Ok(null));
      sl.registerFactory<ModeChoiceBloc>(
        () => ModeChoiceBloc(registerDevice: MockRegisterDevice()),
      );
      await pumpParentApp(tester);

      await tester.tap(find.byKey(const Key('unpaired_back')));
      await tester.pumpAndSettle();
      expect(
        find.text('هذا الجوال ما انربط بأحد بعد، فما راح يضيع أي شي.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('unpaired_back_cancel')));
      await tester.pumpAndSettle();
      expect(find.byType(QrPanel), findsOneWidget);
      verifyNever(() => startOver(any()));

      await tester.tap(find.byKey(const Key('unpaired_back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('unpaired_back_confirm')));
      await tester.pumpAndSettle();

      verify(() => startOver(any())).called(1);
      expect(find.byType(ModeChoicePage), findsOneWidget);
    },
  );

  testWidgets('a claimed QR moves the unpaired parent to home', (tester) async {
    when(() => getState(any())).thenAnswer((_) async => const Ok(null));
    whenListen(
      qrBloc,
      Stream.fromIterable([const QrPanelClaimed('01JPROFILE')]),
      initialState: QrPanelShowing(
        code: tPairingCode,
        refreshIn: const Duration(minutes: 4),
      ),
    );
    await pumpParentApp(tester);

    expect(find.byType(QrPanel), findsNothing);
    expect(find.byKey(const Key('parent_home_settings')), findsOneWidget);
  });

  testWidgets('paired: gear → settings → «إضافة متابع» shows the QR panel', (
    tester,
  ) async {
    when(() => getState(any())).thenAnswer((_) async => const Ok('01JPROFILE'));
    await pumpParentApp(tester);

    expect(find.text('ما فيه أدوية اليوم'), findsOneWidget);
    final gear = tester.getSize(find.byKey(const Key('parent_home_settings')));
    expect(gear.height, greaterThanOrEqualTo(96));

    await tester.tap(find.byKey(const Key('parent_home_settings')));
    await tester.pumpAndSettle();
    expect(find.byType(ParentSettingsPage), findsOneWidget);
    expect(
      tester
          .getSize(find.byKey(const Key('parent_settings_add_follower')))
          .height,
      greaterThanOrEqualTo(96),
    );

    await tester.tap(find.text('إضافة متابع'));
    await tester.pumpAndSettle();
    expect(find.byType(QrPanelPage), findsOneWidget);
    expect(find.byType(QrPanel), findsOneWidget);
  });

  testWidgets('from settings, a claimed QR pops back', (tester) async {
    when(() => getState(any())).thenAnswer((_) async => const Ok('01JPROFILE'));
    await pumpParentApp(tester);
    await tester.tap(find.byKey(const Key('parent_home_settings')));
    await tester.pumpAndSettle();

    whenListen(
      qrBloc,
      Stream.fromIterable([const QrPanelClaimed('01JPROFILE')]),
      initialState: QrPanelShowing(
        code: tPairingCode,
        refreshIn: const Duration(minutes: 4),
      ),
    );
    await tester.tap(find.text('إضافة متابع'));
    await tester.pumpAndSettle();

    expect(find.byType(QrPanelPage), findsNothing);
    expect(find.byType(ParentSettingsPage), findsOneWidget);
    expect(Routes.parentPair, '/parent/pair');
  });

  group('replaced phone', () {
    testWidgets(
      'a revoked token on open shows the QR with «تم نقل البيانات لجهاز ثاني»',
      (tester) async {
        when(() => getState(any()))
            .thenAnswer((_) async => const Ok('01JPROFILE'));
        when(() => verifyPairing(any()))
            .thenAnswer((_) async => const Err(AuthFailure()));
        await pumpParentApp(tester);

        expect(find.byType(QrPanel), findsOneWidget);
        expect(find.text('تم نقل البيانات لجهاز ثاني'), findsOneWidget);
        final notice = tester.widget<Text>(
          find.byKey(const Key('qr_panel_notice')),
        );
        expect(notice.style?.color, AppColors.inkSecondary);
        verify(() => recover(any())).called(1);
      },
    );

    testWidgets(
      'detached without revocation = deleted remotely: wipe, QR with the deleted notice',
      (tester) async {
        when(() => getState(any()))
            .thenAnswer((_) async => const Ok('01JPROFILE'));
        when(() => verifyPairing(any()))
            .thenAnswer((_) async => const Ok(null));
        await pumpParentApp(tester);

        expect(find.byType(QrPanel), findsOneWidget);
        expect(find.text('تم حذف البيانات'), findsOneWidget);
        final notice = tester.widget<Text>(
          find.byKey(const Key('qr_panel_notice')),
        );
        expect(notice.style?.color, AppColors.inkSecondary);
        verify(() => forgetDeleted(any())).called(1);
        verifyNever(() => recover(any()));
      },
    );

    testWidgets('the snapshot answers 404: wipe, QR with the deleted notice', (
      tester,
    ) async {
      when(() => getState(any()))
          .thenAnswer((_) async => const Ok('01JPROFILE'));
      when(() => syncSnapshot(any()))
          .thenAnswer((_) async => const Err(NotFoundFailure()));
      await pumpParentApp(tester);

      expect(find.byType(QrPanel), findsOneWidget);
      expect(find.text('تم حذف البيانات'), findsOneWidget);
      verify(() => forgetDeleted(any())).called(1);
    });

    testWidgets(
      'profile_deleted while settings are open: back to the QR with the deleted notice',
      (tester) async {
        when(() => getState(any()))
            .thenAnswer((_) async => const Ok('01JPROFILE'));
        await pumpParentApp(tester);
        await tester.tap(find.byKey(const Key('parent_home_settings')));
        await tester.pumpAndSettle();
        expect(find.byType(ParentSettingsPage), findsOneWidget);

        deletions.add(const ProfileDeletedSignal('01JOTHER'));
        await tester.pumpAndSettle();
        expect(find.byType(ParentSettingsPage), findsOneWidget);
        verifyNever(() => forgetDeleted(any()));

        deletions.add(const ProfileDeletedSignal('01JPROFILE'));
        await tester.pumpAndSettle();
        expect(find.byType(ParentSettingsPage), findsNothing);
        expect(find.byType(QrPanel), findsOneWidget);
        expect(find.text('تم حذف البيانات'), findsOneWidget);
        verify(() => forgetDeleted(any())).called(1);
      },
    );

    testWidgets(
      'replaced while settings are open: back to the parent area with the notice',
      (tester) async {
        when(() => getState(any()))
            .thenAnswer((_) async => const Ok('01JPROFILE'));
        await pumpParentApp(tester);
        await tester.tap(find.byKey(const Key('parent_home_settings')));
        await tester.pumpAndSettle();
        expect(find.byType(ParentSettingsPage), findsOneWidget);

        when(() => verifyPairing(any()))
            .thenAnswer((_) async => const Err(AuthFailure()));
        await tester.pump(const Duration(seconds: 60));
        await tester.pumpAndSettle();

        expect(find.byType(ParentSettingsPage), findsNothing);
        expect(find.byType(QrPanel), findsOneWidget);
        expect(find.text('تم نقل البيانات لجهاز ثاني'), findsOneWidget);
      },
    );

    testWidgets('app resume verifies again', (tester) async {
      when(() => getState(any()))
          .thenAnswer((_) async => const Ok('01JPROFILE'));
      await pumpParentApp(tester);
      verify(() => verifyPairing(any())).called(1);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(minutes: 3));
      verifyNever(() => verifyPairing(any()));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      verify(() => verifyPairing(any())).called(1);
    });
  });

  group('home doses', () {
    setUp(
      () =>
          when(() => getState(any()))
              .thenAnswer((_) async => const Ok('01JPROFILE')),
    );

    void tallPhone(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 3600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
    }

    testWidgets(
      'next dose «الدواء الجاي: ٨:٠٠ — دواء الضغط» with its photo, then the rest of today (ar, RTL)',
      (tester) async {
        tallPhone(tester);
        home.answer(homeAt(tNow7));
        await pumpParentApp(tester);

        expect(find.text('الدواء الجاي: ٨:٠٠ — دواء الضغط'), findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('parent_next_dose_text')))
              .style,
          AppTypography.parentDisplay,
        );
        final image = tester.widget<Image>(
          find.byKey(const Key('parent_next_dose_photo')),
        );
        expect(
          (image.image as FileImage).file.path,
          '/support/photos/$tPhotoId.jpg',
        );
        expect(
          find.byKey(const Key('parent_next_dose_tomorrow')),
          findsNothing,
        );
        expect(find.text('باقي أدوية اليوم'), findsOneWidget);
        expect(find.byKey(rowKey(14)), findsOneWidget);
        expect(find.byKey(rowKey(20)), findsOneWidget);
        expect(find.text('١٤:٠٠'), findsOneWidget);
        expect(find.text('٢٠:٠٠'), findsOneWidget);
        expect(find.byKey(rowKey(8)), findsNothing);
        expect(
          Directionality.of(tester.element(find.byKey(rowKey(14)))),
          TextDirection.rtl,
        );
        expect(
          find.descendant(
            of: find.byKey(rowKey(14)),
            matching: find.byType(InkWell),
          ),
          findsNothing,
        );
        expect(find.text('فات وقته، اضغط إذا أخذته'), findsNothing);
      },
    );

    testWidgets('English: "Next dose: 8:00 — …" with Western digits', (
      tester,
    ) async {
      tallPhone(tester);
      home.answer(homeAt(tNow7));
      await language.close();
      language = languageCubitWith(AppLanguage.en);
      await pumpParentApp(tester);

      expect(find.text('Next dose: 8:00 — دواء الضغط'), findsOneWidget);
      expect(find.text('14:00'), findsOneWidget);
      expect(find.text('Rest of today'), findsOneWidget);
    });

    testWidgets(
      'two medicines in the next slot: names joined, photo of the medicine that has one',
      (tester) async {
        tallPhone(tester);
        final noPhoto = alarmMedicine('m0', name: 'فيتامين', times: ['08:00']);
        final snapshot = alarmSnapshot([noPhoto, ...tHomeMedicines]);
        final withPaths = homeAt(tNow7, snapshot: snapshot);
        home.answer(withPaths);
        await pumpParentApp(tester);

        expect(
          find.text('الدواء الجاي: ٨:٠٠ — فيتامين، دواء الضغط'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('parent_next_dose_photo')), findsOneWidget);
      },
    );

    testWidgets('no local photo file → the pill placeholder', (tester) async {
      tallPhone(tester);
      home.answer(homeAt(tNow7, photoPaths: const {}));
      await pumpParentApp(tester);

      expect(
        find.byKey(const Key('parent_next_dose_placeholder')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('parent_next_dose_photo')), findsNothing);
      expect(find.byType(PillPlaceholder), findsOneWidget);
    });

    testWidgets(
      'everything today confirmed: the next dose is labelled «بكرة»',
      (tester) async {
        tallPhone(tester);
        home.answer(
          homeAt(
            tNow7,
            confirmed: {
              for (final s in tHomeSlots.take(3))
                for (final m in s.medicines) doseKey(m.id, s.scheduledAt),
            },
          ),
        );
        await pumpParentApp(tester);

        expect(find.text('بكرة'), findsOneWidget);
        expect(find.text('الدواء الجاي: ٨:٠٠ — دواء الضغط'), findsOneWidget);
        expect(
          find.byKey(const Key('parent_home_remaining_title')),
          findsNothing,
        );
      },
    );

    testWidgets('a next dose two days away shows its date, not «بكرة»', (
      tester,
    ) async {
      tallPhone(tester);
      final slot = tHomeSlots.first;
      home.answer(
        ParentDoses(
          next: HomeSlot(slot: slot, hour: 8, minute: 0, past: false),
          nextIsLaterDay: true,
          nextLaterDate: const CalendarDate(2026, 12, 9),
          today: const [],
          photoPaths: tPhotoPaths,
        ),
      );
      await pumpParentApp(tester);

      final label = tester
          .widget<Text>(find.byKey(const Key('parent_next_dose_tomorrow')))
          .data!;
      expect(label, isNot('بكرة'));
      expect(label, contains('٩'));
      expect(label, isNot(contains('9')));
      expect(find.text('بكرة'), findsNothing);
    });

    testWidgets('no slot: «ما فيه أدوية اليوم» in place of the next dose', (
      tester,
    ) async {
      tallPhone(tester);
      await pumpParentApp(tester);

      expect(find.byKey(const Key('parent_home_empty')), findsOneWidget);
      expect(find.text('ما فيه أدوية اليوم'), findsOneWidget);
      expect(find.byKey(const Key('parent_next_dose')), findsNothing);
    });

    testWidgets('a confirmation reloads the home', (tester) async {
      tallPhone(tester);
      home.answer(homeAt(tNow7));
      await pumpParentApp(tester);
      expect(find.text('الدواء الجاي: ٨:٠٠ — دواء الضغط'), findsOneWidget);

      final first = tHomeSlots.first;
      home.answer(
        homeAt(
          tNow7,
          confirmed: {doseKey(first.medicines.single.id, first.scheduledAt)},
        ),
      );
      home.confirmations.add(null);
      await tester.pumpAndSettle();

      expect(find.text('الدواء الجاي: ١٤:٠٠ — دواء السكر'), findsOneWidget);
      expect(find.byKey(rowKey(14)), findsNothing);
      expect(find.byKey(rowKey(20)), findsOneWidget);
    });

    testWidgets('a sync push that loads a new copy refreshes the doses', (
      tester,
    ) async {
      tallPhone(tester);
      await pumpParentApp(tester);
      expect(find.byKey(const Key('parent_home_empty')), findsOneWidget);

      when(() => getLocal(any())).thenAnswer((_) async => const Ok(tSnapshot5));
      home.answer(homeAt(tNow7));
      signals.controller.add(tSyncSignal6);
      await tester.pumpAndSettle();

      verify(() => handleSignal(tSyncSignal6)).called(1);
      expect(find.text('الدواء الجاي: ٨:٠٠ — دواء الضغط'), findsOneWidget);
    });

    testWidgets('resume pulls again and recomputes', (tester) async {
      tallPhone(tester);
      await pumpParentApp(tester);
      verify(() => syncSnapshot(any())).called(1);
      clearInteractions(home.getDoses);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      verify(() => syncSnapshot(any())).called(1);
      verify(() => home.getDoses(any())).called(greaterThanOrEqualTo(1));
    });

    testWidgets('offline: a failed pull shows no error text', (tester) async {
      tallPhone(tester);
      when(() => syncSnapshot(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
      home.answer(homeAt(tNow7));
      await pumpParentApp(tester);

      expect(find.text('الدواء الجاي: ٨:٠٠ — دواء الضغط'), findsOneWidget);
      expect(find.textContaining('حاول'), findsNothing);
      expect(find.text('ما فيه اتصال'), findsNothing);
    });

    testWidgets('every tap target is at least 96 dp: gear and late rows', (
      tester,
    ) async {
      tallPhone(tester);
      home.answer(homeAt(tNow9, extraTimes: const ['08:30', '08:45']));
      await pumpParentApp(tester);

      final inkWells = find.byType(InkWell);
      expect(inkWells, findsAtLeastNWidgets(3));
      for (final element in inkWells.evaluate()) {
        expect(
          (element.renderObject! as RenderBox).size.height,
          greaterThanOrEqualTo(AppSpacing.parentTouchMin),
        );
      }
      expect(
        tester.getSize(find.byKey(const Key('parent_home_settings'))).height,
        greaterThanOrEqualTo(AppSpacing.parentTouchMin),
      );
      for (final hour in const [8, 20]) {
        expect(
          tester.getSize(find.byKey(rowKey(hour))).height,
          greaterThanOrEqualTo(AppSpacing.parentTouchMin),
        );
      }
    });

    testWidgets(
      'late tap: the 08:00 row at 09:00 opens its alarm silently; «أخذته ✓» confirms',
      (tester) async {
        tallPhone(tester);
        home.answer(homeAt(tNow9));
        await pumpParentApp(tester);

        expect(find.text('الدواء الجاي: ١٤:٠٠ — دواء السكر'), findsOneWidget);
        expect(find.text('فات وقته، اضغط إذا أخذته'), findsOneWidget);

        await tester.tap(find.byKey(rowKey(8)));
        await tester.pumpAndSettle();
        final page = tester.widget<AlarmPage>(find.byType(AlarmPage));
        expect(page.slot.isSilent, isTrue);
        expect(page.slot.slot, tHomeSlots.first);
        expect(page.slot.photoPaths, tPhotoPaths);

        await tester.pump(const Duration(minutes: 6));
        verifyNever(() => stopRing(any()));

        await tester.tap(find.text('أخذته ✓'));
        await tester.pump();
        verify(
          () => confirm((
            slot: AlarmSlot.late(
              slot: tHomeSlots.first,
              photoPaths: tPhotoPaths,
            ),
            takenAt: tNow9,
          )),
        ).called(1);
        expect(find.text('تم ✓'), findsOneWidget);

        final first = tHomeSlots.first;
        home.answer(
          homeAt(
            tNow9,
            confirmed: {doseKey(first.medicines.single.id, first.scheduledAt)},
          ),
        );
        home.confirmations.add(null);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.byType(AlarmPage), findsNothing);
        expect(find.byKey(rowKey(8)), findsNothing);
        verifyNever(() => stopRing(any()));
      },
    );
  });

  group('battery first run', () {
    void registerWith(PlatformInfo platform, {bool done = false}) {
      sl.unregister<PlatformInfo>();
      sl.registerSingleton<PlatformInfo>(platform);
      sl.unregister<BatteryFirstRunBloc>();
      sl.registerFactory<BatteryFirstRunBloc>(
        () => BatteryFirstRunBloc(platform: platform, store: home.store),
      );
      home.store.done = done;
    }

    testWidgets(
      'Android, paired, flag unset: guidance before the home; «تم» → home, flag stored',
      (tester) async {
        when(() => getState(any()))
            .thenAnswer((_) async => const Ok('01JPROFILE'));
        registerWith(const PlatformInfo(platform: AppPlatform.android));
        await pumpParentApp(tester);

        expect(find.byType(BatteryGuidance), findsOneWidget);
        expect(find.byKey(const Key('parent_home_settings')), findsNothing);

        await tester.tap(find.byKey(const Key('battery_done')));
        await tester.pumpAndSettle();
        expect(find.byType(BatteryGuidance), findsNothing);
        expect(find.byKey(const Key('parent_home_settings')), findsOneWidget);
        expect(home.store.done, isTrue);
      },
    );

    testWidgets(
      'Android, guidance showing: the first pull, outbox send and schedule still run',
      (tester) async {
        when(() => getState(any()))
            .thenAnswer((_) async => const Ok('01JPROFILE'));
        registerWith(const PlatformInfo(platform: AppPlatform.android));
        await pumpParentApp(tester);

        expect(find.byType(BatteryGuidance), findsOneWidget);
        verify(() => syncSnapshot(any())).called(1);
        verify(() => schedule(any())).called(1);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        verify(() => syncSnapshot(any())).called(1);
        expect(find.byType(BatteryGuidance), findsOneWidget);
      },
    );

    testWidgets('Android, flag stored (reopen): straight to the home', (
      tester,
    ) async {
      when(() => getState(any()))
          .thenAnswer((_) async => const Ok('01JPROFILE'));
      registerWith(
        const PlatformInfo(platform: AppPlatform.android),
        done: true,
      );
      await pumpParentApp(tester);

      expect(find.byType(BatteryGuidance), findsNothing);
      expect(find.byKey(const Key('parent_home_settings')), findsOneWidget);
    });

    testWidgets('iOS paired: no guidance', (tester) async {
      when(() => getState(any()))
          .thenAnswer((_) async => const Ok('01JPROFILE'));
      registerWith(const PlatformInfo(platform: AppPlatform.ios, iosMajor: 26));
      await pumpParentApp(tester);

      expect(find.byType(BatteryGuidance), findsNothing);
      expect(find.byKey(const Key('parent_home_settings')), findsOneWidget);
    });

    testWidgets('Android unpaired: the QR as before', (tester) async {
      when(() => getState(any())).thenAnswer((_) async => const Ok(null));
      registerWith(const PlatformInfo(platform: AppPlatform.android));
      await pumpParentApp(tester);

      expect(find.byType(QrPanel), findsOneWidget);
      expect(find.byType(BatteryGuidance), findsNothing);
    });
  });

  group('battery settings entry', () {
    setUp(
      () =>
          when(() => getState(any()))
              .thenAnswer((_) async => const Ok('01JPROFILE')),
    );

    testWidgets(
      'Android: «إعدادات البطارية» (≥ 96 dp) opens the guidance; «تم» pops back',
      (tester) async {
        sl.unregister<PlatformInfo>();
        sl.registerSingleton<PlatformInfo>(
          const PlatformInfo(platform: AppPlatform.android),
        );
        home.store.done = true;
        await pumpParentApp(tester);
        await tester.tap(find.byKey(const Key('parent_home_settings')));
        await tester.pumpAndSettle();

        final entry = find.byKey(const Key('parent_settings_battery'));
        expect(find.text('إعدادات البطارية'), findsOneWidget);
        expect(
          tester.getSize(entry).height,
          greaterThanOrEqualTo(AppSpacing.parentTouchMin),
        );
        await tester.tap(entry);
        await tester.pumpAndSettle();
        expect(find.byType(BatteryGuidance), findsOneWidget);

        await tester.tap(find.byKey(const Key('battery_done')));
        await tester.pumpAndSettle();
        expect(find.byType(BatteryGuidance), findsNothing);
        expect(find.byType(ParentSettingsPage), findsOneWidget);
      },
    );

    testWidgets('iOS: no battery entry', (tester) async {
      await pumpParentApp(tester);
      await tester.tap(find.byKey(const Key('parent_home_settings')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('parent_settings_battery')), findsNothing);
      expect(
        find.byKey(const Key('parent_settings_add_follower')),
        findsOneWidget,
      );
    });
  });
}
