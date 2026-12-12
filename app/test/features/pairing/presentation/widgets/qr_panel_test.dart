import 'package:app/src/core/constants/colors.dart';
import 'package:app/src/features/pairing/presentation/bloc/qr_panel_bloc.dart';
import 'package:app/src/features/pairing/presentation/widgets/qr_panel.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../helpers/mocks.dart';
import '../../../../helpers/pump_app.dart';

class _MockQrPanelBloc extends MockBloc<QrPanelEvent, QrPanelState>
    implements QrPanelBloc {}

void main() {
  late _MockQrPanelBloc bloc;
  late MockScreenAwake screenAwake;
  late List<String> claimed;
  late int revoked;

  setUp(() {
    bloc = _MockQrPanelBloc();
    screenAwake = MockScreenAwake();
    claimed = [];
    revoked = 0;
    when(() => screenAwake.enable()).thenAnswer((_) async {});
    when(() => screenAwake.disable()).thenAnswer((_) async {});
  });

  Future<void> pump(
    WidgetTester tester, {
    Locale locale = const Locale('ar'),
    String? notice,
  }) {
    return tester.pumpWidget(
      wrapWithApp(
        Scaffold(
          body: QrPanel(
            bloc: bloc,
            screenAwake: screenAwake,
            onClaimed: claimed.add,
            onRevoked: () => revoked++,
            notice: notice,
          ),
        ),
        locale: locale,
      ),
    );
  }

  testWidgets(
    'shows the code as dawatime:pair:<code> with the countdown, at least 240 dp',
    (tester) async {
      when(() => bloc.state).thenReturn(
        QrPanelShowing(
          code: tPairingCode,
          refreshIn: const Duration(minutes: 4, seconds: 30),
        ),
      );
      await pump(tester, locale: const Locale('en'));

      final qr = tester.widget<PairingQrImage>(find.byType(PairingQrImage));
      expect(qr.data, 'dawatime:pair:${tPairingCode.code}');
      expect(find.byType(QrImageView), findsOneWidget);
      expect(
        tester.getSize(find.byType(QrImageView)).width,
        greaterThanOrEqualTo(240),
      );
      expect(find.text('The code refreshes in 4:30'), findsOneWidget);
      verify(() => bloc.add(const QrPanelStarted())).called(1);
    },
  );

  testWidgets(
    'shows the 8-digit number under the QR, grouped 4 + 4, read digit by digit',
    (tester) async {
      when(() => bloc.state).thenReturn(
        QrPanelShowing(
          code: tPairingCode,
          refreshIn: const Duration(minutes: 4, seconds: 30),
        ),
      );
      await pump(tester);

      expect(
        find.text(
          'من جوال المتابع: إضافة والد، ثم امسح الكود أو اكتب الرقم اللي تحته',
        ),
        findsOneWidget,
      );
      expect(find.text('0482 7316'), findsOneWidget);
      expect(
        find.bySemanticsLabel('رقم الربط 0 4 8 2 7 3 1 6'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Arabic countdown and title, RTL', (tester) async {
    when(() => bloc.state).thenReturn(
      QrPanelShowing(
        code: tPairingCode,
        refreshIn: const Duration(seconds: 65),
      ),
    );
    await pump(tester);

    expect(find.text('خل المتابع يمسح هذا الكود'), findsOneWidget);
    final countdown = tester
        .widget<Text>(find.byKey(const Key('qr_panel_countdown')))
        .data!;
    expect(countdown, startsWith('الكود يتجدد بعد '));
    expect(
      Directionality.of(tester.element(find.byType(QrImageView))),
      TextDirection.rtl,
    );
  });

  testWidgets('keeps the screen awake while shown and releases it on dispose', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(const QrPanelLoading());
    await pump(tester);
    verify(() => screenAwake.enable()).called(1);
    verifyNever(() => screenAwake.disable());

    await tester.pumpWidget(wrapWithApp(const SizedBox()));
    verify(() => screenAwake.disable()).called(1);
  });

  testWidgets('a failed issue shows the neutral message and retries', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(const QrPanelFailed());
    await pump(tester);

    expect(
      find.text('ما قدرنا نجهز الكود. تأكد من الاتصال وحاول مرة ثانية.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('qr_panel_retry')));
    verify(() => bloc.add(const QrPanelRetried())).called(1);
  });

  testWidgets('a claim reports the profile id once', (tester) async {
    whenListen(
      bloc,
      Stream.fromIterable([const QrPanelClaimed('01JPROFILE')]),
      initialState: QrPanelShowing(
        code: tPairingCode,
        refreshIn: const Duration(minutes: 4),
      ),
    );
    await pump(tester);
    await tester.pump();

    expect(claimed, ['01JPROFILE']);
  });

  testWidgets('a revoked token (401) reports onRevoked', (tester) async {
    whenListen(
      bloc,
      Stream.fromIterable([const QrPanelFailed(revoked: true)]),
      initialState: const QrPanelLoading(),
    );
    await pump(tester);
    await tester.pump();

    expect(revoked, 1);
  });

  test('countdown format is m:ss', () {
    expect(
      formatCountdown(const Duration(minutes: 4, seconds: 5), 'en'),
      '4:05',
    );
    expect(formatCountdown(const Duration(seconds: -3), 'en'), '0:00');
  });

  testWidgets('pauses the bloc in the background and resumes it on return', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(const QrPanelLoading());
    await pump(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    verify(() => bloc.add(const QrPanelPaused())).called(2);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    verify(() => bloc.add(const QrPanelResumed())).called(1);
  });

  testWidgets('an optional notice shows above the title in neutral ink', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(
      QrPanelShowing(code: tPairingCode, refreshIn: const Duration(minutes: 4)),
    );
    await pump(tester, notice: 'تم نقل البيانات لجهاز ثاني');

    final notice = find.byKey(const Key('qr_panel_notice'));
    expect(tester.widget<Text>(notice).data, 'تم نقل البيانات لجهاز ثاني');
    expect(tester.widget<Text>(notice).style?.color, AppColors.inkSecondary);
    expect(
      tester.getTopLeft(notice).dy,
      lessThan(tester.getTopLeft(find.text('خل المتابع يمسح هذا الكود')).dy),
    );
  });

  testWidgets('no notice by default', (tester) async {
    when(() => bloc.state).thenReturn(
      QrPanelShowing(code: tPairingCode, refreshIn: const Duration(minutes: 4)),
    );
    await pump(tester);

    expect(find.byKey(const Key('qr_panel_notice')), findsNothing);
  });
}
