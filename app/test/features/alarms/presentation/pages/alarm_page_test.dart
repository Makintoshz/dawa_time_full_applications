import 'dart:async';

import 'package:app/src/core/constants/colors.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/core/widgets/pill_placeholder.dart';
import 'package:app/src/features/alarms/domain/entities/alarm_slot.dart';
import 'package:app/src/features/alarms/domain/entities/dose_slot.dart';
import 'package:app/src/features/alarms/presentation/bloc/alarm_bloc.dart';
import 'package:app/src/features/alarms/presentation/pages/alarm_page.dart';
import 'package:app/src/localization/localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/alarm_data.dart';
import '../../../../helpers/alarm_fakes.dart';
import '../../../../helpers/pump_app.dart';

final _three = AlarmSlot(
  slot: DoseSlot(
    profileId: tAlarmProfile,
    scheduledAt: DateTime.utc(2026, 12, 7, 5),
    medicines: [
      alarmMedicine(
        'm1',
        name: 'دواء الضغط',
        dose: 'حبة واحدة',
        photoId: 'ph1',
      ),
      alarmMedicine('m2', name: 'دواء السكر', dose: 'حبتين'),
      alarmMedicine('m3', name: 'فيتامين د', dose: 'حبة'),
    ],
  ),
  ring: 1,
  platformId: 'p1',
  photoPaths: const {'ph1': '/nonexistent/ph1.jpg'},
);

void main() {
  late MockConfirmSlot confirm;
  late MockStopRing stopRing;
  late FakeHaptics haptics;
  late FakeAnnouncer announcer;
  late MockSendPendingConfirmations send;

  setUpAll(() {
    registerFallbackValue((slot: _three, takenAt: DateTime.utc(2026)));
    registerFallbackValue(const NoParams());
  });

  setUp(() {
    confirm = MockConfirmSlot();
    stopRing = MockStopRing();
    haptics = FakeHaptics();
    announcer = FakeAnnouncer();
    when(() => confirm(any())).thenAnswer((_) async => const Ok(null));
    when(() => stopRing(any())).thenAnswer((_) async => const Ok(null));
    send = MockSendPendingConfirmations();
    when(() => send(any()))
        .thenAnswer((_) async => const Err(NetworkFailure()));
  });

  Future<void> pumpAlarm(
    WidgetTester tester, {
    Locale locale = const Locale('ar'),
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: AppTheme.light,
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: Text('home')),
      ),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => AlarmPage(
              slot: _three,
              announcer: announcer,
              bloc: AlarmBloc(
                slot: _three,
                confirm: confirm,
                stopRing: stopRing,
                haptics: haptics,
                sendOutbox: send,
              ),
            ),
          ),
        );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'three medicines: rows with name, dose, file photo and placeholder',
    (tester) async {
      await pumpAlarm(tester);

      expect(find.text('دواء الضغط'), findsOneWidget);
      expect(find.text('حبة واحدة'), findsOneWidget);
      expect(find.text('دواء السكر'), findsOneWidget);
      expect(find.byKey(const Key('alarm_photo_m1')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('alarm_medicine_m2')),
          matching: find.byType(PillPlaceholder),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('more than two medicines scroll', (tester) async {
    await pumpAlarm(tester);
    final list = find.byKey(const Key('alarm_medicines'));
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)),
        )
        .position;
    expect(position.maxScrollExtent, greaterThan(0));
    await tester.drag(list, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('فيتامين د'), findsOneWidget);
  });

  testWidgets(
    'alarm colors, «أخذته ✓» ≥ 96 dp and 20 % of the height, snooze target ≥ 96 dp',
    (tester) async {
      await pumpAlarm(tester);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
      expect(scaffold.backgroundColor, AppColors.alarmSurface);
      final confirmButton = tester.widget<FilledButton>(
        find.byKey(const Key('alarm_confirm')),
      );
      expect(
        confirmButton.style!.backgroundColor!.resolve({}),
        AppColors.alarmConfirm,
      );
      expect(
        confirmButton.style!.foregroundColor!.resolve({}),
        AppColors.alarmConfirmInk,
      );
      expect(find.text('أخذته ✓'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('alarm_confirm'))).height,
        128,
      );
      expect(
        tester.getSize(find.byKey(const Key('alarm_snooze'))).height,
        greaterThanOrEqualTo(96),
      );
      expect(find.text('أذكرني بعد شوي'), findsOneWidget);
      final name = tester.widget<Text>(find.text('دواء الضغط'));
      expect(name.style!.color, AppColors.alarmInk);
      expect(name.style!.fontSize, AppTypography.parentDisplay.fontSize);
      expect(
        tester.widget<Text>(find.text('حبة واحدة')).style!.color,
        AppColors.alarmInkSoft,
      );
    },
  );

  testWidgets('system back does not dismiss it', (tester) async {
    await pumpAlarm(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('alarm_confirm')), findsOneWidget);
  });

  testWidgets(
    'confirm: «تم ✓» with the check animation for 2 s, haptic, then closes',
    (tester) async {
      await pumpAlarm(tester);
      await tester.tap(find.byKey(const Key('alarm_confirm')));
      await tester.pump();

      expect(find.text('تم ✓'), findsOneWidget);
      expect(find.byKey(const Key('alarm_check_animation')), findsOneWidget);
      expect(haptics.successes, 1);
      verify(() => confirm(any())).called(1);

      await tester.pump(const Duration(milliseconds: 1900));
      expect(find.text('تم ✓'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(find.byKey(const Key('alarm_confirm')), findsNothing);
    },
  );

  testWidgets('a hanging send: «تم ✓» for 2 s, then closes, no error', (
    tester,
  ) async {
    final hang = Completer<Result<void>>();
    when(() => send(any())).thenAnswer((_) => hang.future);
    await pumpAlarm(tester);
    await tester.tap(find.byKey(const Key('alarm_confirm')));
    await tester.pump();

    expect(find.text('تم ✓'), findsOneWidget);
    verify(() => send(any())).called(1);
    await tester.pump(const Duration(milliseconds: 2100));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('Reduce Motion: no check animation, «تم ✓» still shows', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpAlarm(tester);
    await tester.tap(find.byKey(const Key('alarm_confirm')));
    await tester.pump();

    expect(find.text('تم ✓'), findsOneWidget);
    expect(find.byKey(const Key('alarm_check_animation')), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('snooze stops the ring and closes', (tester) async {
    await pumpAlarm(tester);
    await tester.tap(find.byKey(const Key('alarm_snooze')));
    await tester.pumpAndSettle();
    verify(() => stopRing('p1')).called(1);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets(
    'announces «وقت الدواء: {name}، {dose}» per medicine, right to left',
    (tester) async {
      await pumpAlarm(tester);
      expect(announcer.messages.map((m) => m.$1), [
        'وقت الدواء: دواء الضغط، حبة واحدة',
        'وقت الدواء: دواء السكر، حبتين',
        'وقت الدواء: فيتامين د، حبة',
      ]);
      expect(announcer.messages.first.$2, TextDirection.rtl);
      final photo = tester.getCenter(find.byKey(const Key('alarm_photo_m1')));
      final name = tester.getCenter(find.text('دواء الضغط'));
      expect(photo.dx, greaterThan(name.dx));
    },
  );

  testWidgets('English texts', (tester) async {
    await pumpAlarm(tester, locale: const Locale('en'));
    expect(find.text('I took it ✓'), findsOneWidget);
    expect(find.text('Remind me later'), findsOneWidget);
    expect(announcer.messages.first, (
      'Medicine time: دواء الضغط, حبة واحدة',
      TextDirection.ltr,
    ));
  });
}
