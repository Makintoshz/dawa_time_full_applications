import 'package:app/src/core/constants/colors.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/onboarding/presentation/bloc/mode_choice_bloc.dart';
import 'package:app/src/features/onboarding/presentation/bloc/mode_choice_event.dart';
import 'package:app/src/features/onboarding/presentation/bloc/mode_choice_state.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_bloc.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_event.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_state.dart';
import 'package:app/src/features/onboarding/presentation/pages/mode_choice_page.dart';
import 'package:app/src/features/settings/domain/entities/app_language.dart';
import 'package:app/src/features/settings/presentation/bloc/language_cubit.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';
import '../../../../helpers/pump_app.dart';
import '../../../../helpers/settings_fakes.dart';

class _MockModeChoiceBloc extends MockBloc<ModeChoiceEvent, ModeChoiceState>
    implements ModeChoiceBloc {}

class _MockSessionBloc extends MockBloc<SessionEvent, SessionState>
    implements SessionBloc {}

void main() {
  late _MockModeChoiceBloc bloc;
  late _MockSessionBloc session;
  late LanguageCubit language;

  setUpAll(() {
    registerFallbackValue(const ModeChosen(DeviceRole.follower));
    registerFallbackValue(const SessionRegistered(DeviceRole.follower));
  });

  setUp(() {
    bloc = _MockModeChoiceBloc();
    session = _MockSessionBloc();
    when(() => session.state).thenReturn(const SessionUnregistered());
    language = languageCubitWith(AppLanguage.device);
  });

  tearDown(() => language.close());

  Future<void> pump(WidgetTester tester, {Locale locale = const Locale('ar')}) {
    return tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<SessionBloc>.value(value: session),
          BlocProvider<LanguageCubit>.value(value: language),
        ],
        child: wrapWithApp(ModeChoicePage(bloc: bloc), locale: locale),
      ),
    );
  }

  testWidgets('Arabic: RTL with both choices', (tester) async {
    when(() => bloc.state).thenReturn(const ModeChoiceIdle());
    await pump(tester);

    expect(find.text('أنا المتابع'), findsOneWidget);
    expect(find.text('هذا جهاز الوالد'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('أنا المتابع'))),
      TextDirection.rtl,
    );
  });

  testWidgets('English: LTR', (tester) async {
    when(() => bloc.state).thenReturn(const ModeChoiceIdle());
    await pump(tester, locale: const Locale('en'));

    expect(find.text("I'm the follower"), findsOneWidget);
    expect(find.text("This is the parent's phone"), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text("I'm the follower"))),
      TextDirection.ltr,
    );
  });

  testWidgets('one primary button, both at least 48 dp tall', (tester) async {
    when(() => bloc.state).thenReturn(const ModeChoiceIdle());
    await pump(tester);

    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(OutlinedButton), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('mode_choice_follower'))).height,
      greaterThanOrEqualTo(AppSpacing.touchMin),
    );
    expect(
      tester.getSize(find.byKey(const Key('mode_choice_parent'))).height,
      greaterThanOrEqualTo(AppSpacing.touchMin),
    );
  });

  testWidgets('tapping a choice asks to confirm, then dispatches its role', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(const ModeChoiceIdle());
    await pump(tester);

    await tester.tap(find.byKey(const Key('mode_choice_parent')));
    await tester.pumpAndSettle();

    expect(
      find.text('بنجهّز هذا الجوال للوالد، اللي ياخذ الدواء. متأكد؟'),
      findsOneWidget,
    );
    verifyNever(() => bloc.add(any()));

    await tester.tap(find.byKey(const Key('mode_choice_confirm_ok')));
    await tester.pumpAndSettle();

    verify(() => bloc.add(const ModeChosen(DeviceRole.parent))).called(1);
  });

  testWidgets('cancelling the confirm registers nothing', (tester) async {
    when(() => bloc.state).thenReturn(const ModeChoiceIdle());
    await pump(tester);

    await tester.tap(find.byKey(const Key('mode_choice_follower')));
    await tester.pumpAndSettle();
    expect(
      find.text('بنجهّز هذا الجوال للمتابع، اللي يتابع أدوية والديه. متأكد؟'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('mode_choice_confirm_cancel')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('mode_choice_confirm_body')), findsNothing);
    verifyNever(() => bloc.add(any()));
  });

  testWidgets(
    'the language toggle is pinned above the title, marks the screen language, applies a tap',
    (tester) async {
      when(() => bloc.state).thenReturn(const ModeChoiceIdle());
      await pump(tester);

      final toggle = find.byKey(const Key('language_toggle'));
      expect(
        tester.getTopLeft(toggle).dy,
        lessThan(tester.getTopLeft(find.text('أهلًا بك في وقت الدواء')).dy),
      );
      expect(find.text('العربية'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(
        tester
            .widget<SegmentedButton<AppLanguage>>(
              find.byType(SegmentedButton<AppLanguage>),
            )
            .selected,
        {AppLanguage.ar},
      );
      expect(
        tester.getSize(find.byKey(const Key('language_toggle_en'))).height,
        greaterThan(0),
      );
      expect(
        tester.getSize(toggle).height,
        greaterThanOrEqualTo(AppSpacing.touchMin),
      );

      await tester.tap(find.byKey(const Key('language_toggle_en')));
      await tester.pumpAndSettle();

      expect(language.state, AppLanguage.en);
    },
  );

  testWidgets('submitting disables both buttons and shows progress', (
    tester,
  ) async {
    when(() => bloc.state)
        .thenReturn(const ModeChoiceSubmitting(DeviceRole.follower));
    await pump(tester);

    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('mode_choice_follower')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const Key('mode_choice_parent')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<SegmentedButton<AppLanguage>>(
            find.byType(SegmentedButton<AppLanguage>),
          )
          .onSelectionChanged,
      isNull,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('failure shows the neutral message and retry', (tester) async {
    when(() => bloc.state).thenReturn(
      const ModeChoiceFailed(
        role: DeviceRole.follower,
        failure: NetworkFailure(),
      ),
    );
    await pump(tester);

    expect(
      find.text('ما قدرنا نسجّل الجهاز. تأكد من الاتصال وحاول مرة ثانية.'),
      findsOneWidget,
    );
    final message = tester.widget<Text>(
      find.byKey(const Key('mode_choice_failure')),
    );
    expect(message.style?.color, AppColors.inkPrimary);
    expect(find.text('حاول مرة ثانية'), findsOneWidget);

    await tester.tap(find.byKey(const Key('mode_choice_retry')));
    verify(() => bloc.add(const ModeChoiceRetried())).called(1);
  });

  testWidgets(
    'too many attempts (429) says so with the wait, not «check your connection»',
    (tester) async {
      when(() => bloc.state).thenReturn(
        const ModeChoiceFailed(
          role: DeviceRole.parent,
          failure: RateLimitFailure(
            retryAfter: Duration(minutes: 47, seconds: 41),
          ),
        ),
      );
      await pump(tester);

      expect(
        find.text('محاولات كثيرة من هذا الاتصال. جرّب بعد 48 دقيقة.'),
        findsOneWidget,
      );
      expect(
        find.text('ما قدرنا نسجّل الجهاز. تأكد من الاتصال وحاول مرة ثانية.'),
        findsNothing,
      );
    },
  );

  testWidgets('too many attempts without Retry-After: a general wait', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(
      const ModeChoiceFailed(
        role: DeviceRole.parent,
        failure: RateLimitFailure(),
      ),
    );
    await pump(tester);

    expect(
      find.text('محاولات كثيرة من هذا الاتصال. جرّب بعد شوي.'),
      findsOneWidget,
    );
  });

  testWidgets('success tells the session bloc', (tester) async {
    whenListen(
      bloc,
      Stream<ModeChoiceState>.fromIterable(const [
        ModeChoiceSucceeded(tParentSession),
      ]),
      initialState: const ModeChoiceSubmitting(DeviceRole.parent),
    );
    await pump(tester);
    await tester.pump();

    verify(() => session.add(const SessionRegistered(DeviceRole.parent)))
        .called(1);
  });
}
