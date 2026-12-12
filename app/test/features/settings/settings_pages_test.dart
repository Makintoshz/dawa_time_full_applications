import 'dart:async';

import 'package:app/src/core/alarm/platform_info.dart';
import 'package:app/src/core/constants/colors.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_bloc.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_state.dart';
import 'package:app/src/features/settings/domain/entities/app_language.dart';
import 'package:app/src/features/settings/presentation/bloc/delete_all_bloc.dart';
import 'package:app/src/features/settings/presentation/bloc/language_cubit.dart';
import 'package:app/src/features/settings/presentation/pages/about_page.dart';
import 'package:app/src/features/settings/presentation/pages/follower_settings_page.dart';
import 'package:app/src/features/settings/presentation/pages/parent_settings_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/settings_fakes.dart';

const _android = PlatformInfo(platform: AppPlatform.android);

void main() {
  late MockDeleteAllData deleteAll;
  late SessionBloc session;
  late LanguageCubit language;

  setUpAll(registerFallbacks);

  setUp(() {
    deleteAll = MockDeleteAllData();
    session = SessionBloc(
      initial: const SessionActive(DeviceRole.follower),
      startPushTokenSync: MockStartPushTokenSync(),
    );
    language = languageCubitWith(AppLanguage.ar);
  });

  tearDown(() async {
    await session.close();
    await language.close();
  });

  Future<DeleteAllBloc> pump(
    WidgetTester tester, {
    required bool parent,
  }) async {
    final bloc = DeleteAllBloc(
      deleteAll: deleteAll,
      role: parent ? DeviceRole.parent : DeviceRole.follower,
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<SessionBloc>.value(value: session),
          BlocProvider<LanguageCubit>.value(value: language),
        ],
        child: wrapWithApp(
          parent
              ? ParentSettingsPage(platform: _android, deleteAllBloc: bloc)
              : FollowerSettingsPage(deleteAllBloc: bloc),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return bloc;
  }

  Future<void> openDialogAndConfirm(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('delete_all_entry')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete_all_confirm')));
  }

  double height(WidgetTester tester, String key) =>
      tester.getSize(find.byKey(Key(key))).height;
  double width(WidgetTester tester, String key) =>
      tester.getSize(find.byKey(Key(key))).width;

  Color? background(WidgetTester tester, String key) => tester
      .widget<ButtonStyleButton>(find.byKey(Key(key)))
      .style
      ?.backgroundColor
      ?.resolve(<WidgetState>{});

  group('parent settings', () {
    testWidgets(
      'keeps add follower and battery first, then language and delete-all; every target ≥ 96 dp',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.5;
        addTearDown(tester.view.reset);
        await pump(tester, parent: true);

        final order = [
          'parent_settings_add_follower',
          'parent_settings_battery',
          'settings_language',
          'delete_all_entry',
        ].map((key) => tester.getTopLeft(find.byKey(Key(key))).dy).toList();
        expect(order, [...order]..sort());
        for (final key in [
          'parent_settings_add_follower',
          'parent_settings_battery',
          'settings_language',
          'delete_all_entry',
        ]) {
          expect(
            height(tester, key),
            greaterThanOrEqualTo(AppSpacing.parentTouchMin),
            reason: key,
          );
        }
        expect(find.text('حذف بياناتي والبدء من جديد'), findsOneWidget);
        expect(background(tester, 'delete_all_entry'), AppColors.danger);
        expect(
          background(tester, 'settings_language'),
          isNot(AppColors.danger),
        );
      },
    );

    testWidgets('the back button is ≥ 96 dp wide and tall', (tester) async {
      final bloc = DeleteAllBloc(deleteAll: deleteAll, role: DeviceRole.parent);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<SessionBloc>.value(value: session),
            BlocProvider<LanguageCubit>.value(value: language),
          ],
          child: wrapWithApp(
            Builder(
              builder: (context) => TextButton(
                key: const Key('open_settings'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ParentSettingsPage(
                      platform: _android,
                      deleteAllBloc: bloc,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open_settings')));
      await tester.pumpAndSettle();

      expect(
        height(tester, 'parent_settings_back'),
        greaterThanOrEqualTo(AppSpacing.parentTouchMin),
      );
      expect(
        width(tester, 'parent_settings_back'),
        greaterThanOrEqualTo(AppSpacing.parentTouchMin),
      );
    });

    testWidgets(
      'the dialog states the parent scope; danger confirm and cancel are ≥ 96 dp',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.5;
        addTearDown(tester.view.reset);
        await pump(tester, parent: true);
        await tester.tap(find.byKey(const Key('delete_all_entry')));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'بنحذف ملف الوالد كله: الأدوية والصور والسجل، عند كل المتابعين.',
          ),
          findsOneWidget,
        );
        expect(find.text('احذف وابدأ من جديد'), findsOneWidget);
        expect(find.text('إلغاء'), findsOneWidget);
        expect(background(tester, 'delete_all_confirm'), AppColors.danger);
        expect(
          height(tester, 'delete_all_confirm'),
          greaterThanOrEqualTo(AppSpacing.parentTouchMin),
        );
        expect(
          height(tester, 'delete_all_cancel'),
          greaterThanOrEqualTo(AppSpacing.parentTouchMin),
        );
        expect(
          width(tester, 'delete_all_confirm'),
          greaterThanOrEqualTo(AppSpacing.parentTouchMin),
        );
        expect(
          width(tester, 'delete_all_cancel'),
          greaterThanOrEqualTo(AppSpacing.parentTouchMin),
        );

        await tester.tap(find.byKey(const Key('delete_all_cancel')));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        verifyNever(() => deleteAll(any()));
      },
    );

    testWidgets(
      'the language dialog lists three choices, marks the current one, rows ≥ 96 dp',
      (tester) async {
        await pump(tester, parent: true);
        await tester.tap(find.byKey(const Key('settings_language')));
        await tester.pumpAndSettle();

        expect(find.text('لغة الجهاز'), findsOneWidget);
        expect(find.text('English'), findsOneWidget);
        expect(find.byKey(const Key('language_selected_ar')), findsOneWidget);
        for (final language in AppLanguage.values) {
          expect(
            height(tester, 'language_option_${language.wireName}'),
            greaterThanOrEqualTo(AppSpacing.parentTouchMin),
          );
        }
        await tester.tap(find.byKey(const Key('language_option_device')));
        await tester.pumpAndSettle();
        expect(language.state, AppLanguage.device);
      },
    );
  });

  group('follower settings', () {
    testWidgets(
      'language, delete-all and about are ≥ 48 dp; the dialog states the follower scope',
      (tester) async {
        await pump(tester, parent: false);

        for (final key in [
          'settings_language',
          'delete_all_entry',
          'settings_about',
        ]) {
          expect(
            height(tester, key),
            greaterThanOrEqualTo(AppSpacing.touchMin),
            reason: key,
          );
        }
        expect(find.text('العربية'), findsOneWidget);

        await tester.tap(find.byKey(const Key('delete_all_entry')));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'بنحذف ربطك بالوالدين. إذا كنت المتابع الوحيد لوالد، نحذف بياناته كلها.',
          ),
          findsOneWidget,
        );
        expect(
          height(tester, 'delete_all_confirm'),
          greaterThanOrEqualTo(AppSpacing.touchMin),
        );
        expect(
          height(tester, 'delete_all_cancel'),
          greaterThanOrEqualTo(AppSpacing.touchMin),
        );
      },
    );

    testWidgets(
      'one wipe button; its dialog says the start screen follows, and the wipe goes there',
      (tester) async {
        when(() => deleteAll(any())).thenAnswer((_) async => const Ok(null));
        await pump(tester, parent: false);

        expect(find.byKey(const Key('change_mode_entry')), findsNothing);
        expect(find.text('حذف بياناتي والبدء من جديد'), findsOneWidget);

        await tester.tap(find.byKey(const Key('delete_all_entry')));
        await tester.pumpAndSettle();
        expect(
          find.text('بعدها ترجع لشاشة البداية وتختار وضع الجوال من جديد.'),
          findsOneWidget,
        );
        expect(find.text('احذف وابدأ من جديد'), findsOneWidget);

        await tester.tap(find.byKey(const Key('delete_all_confirm')));
        await tester.pump();
        await tester.pump();

        verify(() => deleteAll(any())).called(1);
        expect(session.state, const SessionUnregistered());
      },
    );

    testWidgets('while the delete runs: spinner, taps ignored, back blocked', (
      tester,
    ) async {
      final pending = Completer<Result<void>>();
      when(() => deleteAll(any())).thenAnswer((_) => pending.future);
      await pump(tester, parent: false);

      await openDialogAndConfirm(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('delete_all_progress')), findsOneWidget);
      expect(
        tester
            .widget<AbsorbPointer>(find.byKey(const Key('delete_all_absorb')))
            .absorbing,
        isTrue,
      );
      expect(
        tester
            .widget<PopScope<Object?>>(
              find.byKey(const Key('delete_all_pop_scope')),
            )
            .canPop,
        isFalse,
      );

      await tester.tap(
        find.byKey(const Key('delete_all_entry')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing);

      pending.complete(const Ok(null));
      await tester.pump();
      await tester.pump();
      expect(session.state, const SessionUnregistered());
      expect(language.state, AppLanguage.device);
    });

    testWidgets('offline: nothing deleted, the offline text shows', (
      tester,
    ) async {
      when(() => deleteAll(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
      await pump(tester, parent: false);

      await openDialogAndConfirm(tester);
      await tester.pumpAndSettle();

      expect(find.text('ما فيه اتصال. جرّب لما يرجع النت.'), findsOneWidget);
      expect(find.byKey(const Key('delete_all_progress')), findsNothing);
      expect(session.state, const SessionActive(DeviceRole.follower));
    });

    testWidgets(
      'a server error: neutral text and retry, which retries without the dialog',
      (tester) async {
        when(() => deleteAll(any()))
            .thenAnswer((_) async => const Err(ServerFailure()));
        await pump(tester, parent: false);

        await openDialogAndConfirm(tester);
        await tester.pumpAndSettle();

        final text = tester.widget<Text>(
          find.byKey(const Key('delete_all_failed')),
        );
        expect(text.data, 'ما قدرنا نحذف البيانات الحين.');
        expect(text.style?.color, AppColors.inkPrimary);
        expect(find.text('حاول مرة ثانية'), findsOneWidget);
        expect(
          height(tester, 'delete_all_retry'),
          greaterThanOrEqualTo(AppSpacing.touchMin),
        );

        await tester.tap(find.byKey(const Key('delete_all_retry')));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        verify(() => deleteAll(DeviceRole.follower)).called(2);
        expect(session.state, const SessionActive(DeviceRole.follower));
      },
    );
  });

  testWidgets('about shows the app name and the version', (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        const AboutPage(versionSource: FakeAppVersionSource('2.4.0')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('about_app_name')), findsOneWidget);
    expect(find.text('وقت الدواء'), findsOneWidget);
    expect(find.text('الإصدار 2.4.0'), findsOneWidget);
  });
}
