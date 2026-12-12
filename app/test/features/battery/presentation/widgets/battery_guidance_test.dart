import 'package:app/src/core/constants/colors.dart';
import 'package:app/src/features/battery/domain/entities/phone_maker.dart';
import 'package:app/src/features/battery/presentation/bloc/battery_guidance_bloc.dart';
import 'package:app/src/features/battery/presentation/widgets/battery_guidance.dart';
import 'package:app/src/localization/localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/battery_fakes.dart';
import '../../../../helpers/pump_app.dart';

void main() {
  late FakeBatterySettings settings;
  late int dones;

  setUp(() {
    settings = FakeBatterySettings();
    dones = 0;
  });

  Future<void> pump(
    WidgetTester tester, {
    Locale locale = const Locale('ar'),
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BatteryGuidance(
          bloc: BatteryGuidanceBloc(settings: settings),
          onDone: () => dones++,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('title, both steps and «تم», every button at least 96 dp', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('خلّ المنبه يرن دايم'), findsOneWidget);
    expect(find.text('اسمح للتطبيق يشتغل بدون توفير البطارية'), findsOneWidget);
    expect(find.text('افتح إعدادات التطبيق'), findsOneWidget);
    expect(find.text('تم'), findsOneWidget);
    for (final key in const [
      'battery_exemption',
      'battery_settings',
      'battery_done',
    ]) {
      expect(
        tester.getSize(find.byKey(Key(key))).height,
        greaterThanOrEqualTo(AppSpacing.parentTouchMin),
      );
    }
    expect(find.byKey(const Key('battery_maker')), findsNothing);
    expect(
      Directionality.of(tester.element(find.text('تم'))),
      TextDirection.rtl,
    );
  });

  testWidgets(
    'the buttons call the settings once each; a granted request shows the done mark',
    (tester) async {
      settings.grantOnRequest = true;
      await pump(tester);

      await tester.tap(find.byKey(const Key('battery_exemption')));
      await tester.pumpAndSettle();
      expect(settings.exemptionRequests, 1);
      expect(find.byKey(const Key('battery_exemption')), findsNothing);
      expect(find.byKey(const Key('battery_exemption_done')), findsOneWidget);
      expect(find.textContaining('تمت هالخطوة'), findsOneWidget);

      await tester.tap(find.byKey(const Key('battery_settings')));
      await tester.pumpAndSettle();
      expect(settings.appSettingsOpens, 1);
    },
  );

  testWidgets('resume rechecks the exemption', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('battery_exemption_done')), findsNothing);

    settings.exempt = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('battery_exemption_done')), findsOneWidget);
  });

  testWidgets('a Xiaomi phone shows its autostart line', (tester) async {
    settings.phoneMaker = PhoneMaker.xiaomi;
    await pump(tester);
    expect(
      find.text(
        'في شاومي: الإعدادات ثم التطبيقات ثم وقت الدواء، وفعّل التشغيل التلقائي.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a Samsung phone in English shows the Samsung line', (
    tester,
  ) async {
    settings.phoneMaker = PhoneMaker.samsung;
    await pump(tester, locale: const Locale('en'));
    expect(
      find.text(
        'On Samsung: Settings, Battery, Background usage limits, add this app to Never sleeping apps.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('«تم» calls onDone', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('battery_done')));
    expect(dones, 1);
  });
}
