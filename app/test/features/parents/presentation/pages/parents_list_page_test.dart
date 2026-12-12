import 'dart:async';

import 'package:app/src/core/constants/colors.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/escalation/presentation/bloc/notification_permission_bloc.dart';
import 'package:app/src/features/pairing/domain/entities/parent_profile_summary.dart';
import 'package:app/src/features/parents/presentation/bloc/parents_list_bloc.dart';
import 'package:app/src/features/parents/presentation/pages/parents_list_page.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/escalation_fakes.dart';
import '../../../../helpers/mocks.dart';
import '../../../../helpers/pump_app.dart';

class _MockParentsListBloc extends MockBloc<ParentsListEvent, ParentsListState>
    implements ParentsListBloc {}

void main() {
  late _MockParentsListBloc bloc;

  setUpAll(() => registerFallbackValue(const ParentsListRequested()));

  setUp(() => bloc = _MockParentsListBloc());

  Future<void> pump(
    WidgetTester tester, {
    ParentProfileSummary? scanResult,
    List<int>? scans,
    List<ParentProfileSummary>? opened,
  }) {
    return tester.pumpWidget(
      wrapWithApp(
        ParentsListPage(
          bloc: bloc,
          permissionBloc: permissionBlocWith(),
          openDetail: (_, parent) async => opened?.add(parent),
          openScanner: (_) async {
            scans?.add(1);
            return scanResult;
          },
        ),
      ),
    );
  }

  testWidgets('loading shows skeleton rows', (tester) async {
    when(() => bloc.state).thenReturn(const ParentsListLoading());
    await pump(tester);

    expect(find.byKey(const Key('parents_list_skeleton')), findsOneWidget);
    verify(() => bloc.add(const ParentsListRequested())).called(1);
  });

  testWidgets('empty: how to start and «إضافة والد» opens the scanner', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(const ParentsListLoaded([]));
    final scans = <int>[];
    await pump(tester, scans: scans);

    expect(find.text('امسح الكود من جهاز الوالد عشان تبدأ'), findsOneWidget);
    await tester.tap(find.text('إضافة والد'));
    await tester.pumpAndSettle();
    expect(scans, [1]);
  });

  testWidgets('two linked parents: two cards by name', (tester) async {
    when(() => bloc.state)
        .thenReturn(const ParentsListLoaded([tParentA, tParentB]));
    await pump(tester);

    expect(find.byKey(Key('parent_card_${tParentA.id}')), findsOneWidget);
    expect(find.byKey(Key('parent_card_${tParentB.id}')), findsOneWidget);
    expect(find.text('الوالدة'), findsOneWidget);
    expect(find.text('الوالد'), findsOneWidget);
    final card = tester.widget<Container>(
      find.byKey(Key('parent_card_${tParentA.id}')),
    );
    expect(card.padding, const EdgeInsets.all(AppSpacing.s4));
    final cardRect = tester.getRect(
      find.byKey(Key('parent_card_${tParentA.id}')),
    );
    final menuRect = tester.getRect(
      find.byKey(Key('parent_card_menu_${tParentA.id}')),
    );
    expect(menuRect.left - cardRect.left, greaterThanOrEqualTo(AppSpacing.s4));
    final surface = tester.widget<Material>(
      find
          .ancestor(
            of: find.byKey(Key('parent_card_open_${tParentA.id}')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(surface.color, AppColors.surfaceRaised);
    expect(surface.shape, isA<RoundedRectangleBorder>());
  });

  testWidgets('a card tap opens that parent detail; the overflow menu stays', (
    tester,
  ) async {
    when(() => bloc.state)
        .thenReturn(const ParentsListLoaded([tParentA, tParentB]));
    final opened = <ParentProfileSummary>[];
    await pump(tester, opened: opened);

    await tester.tap(find.text('الوالدة'));
    await tester.pumpAndSettle();

    expect(opened, [tParentA]);
    expect(find.byKey(Key('parent_card_menu_${tParentA.id}')), findsOneWidget);
  });

  testWidgets('a failed load: neutral message and retry', (tester) async {
    when(() => bloc.state).thenReturn(const ParentsListFailed());
    await pump(tester);

    expect(find.text('ما قدرنا نجيب القائمة. حاول مرة ثانية.'), findsOneWidget);
    await tester.tap(find.text('حاول مرة ثانية'));
    verify(() => bloc.add(const ParentsListRequested())).called(2);
  });

  testWidgets(
    'after a link the list reloads and the snackbar names the parent',
    (tester) async {
      when(() => bloc.state).thenReturn(const ParentsListLoaded([]));
      await pump(tester, scanResult: tParentA);

      await tester.tap(find.text('إضافة والد'));
      await tester.pump();
      await tester.pump();

      verify(() => bloc.add(const ParentsListRefreshed())).called(1);
      expect(find.text('تم ربطك بـ الوالدة'), findsOneWidget);
    },
  );

  testWidgets('empty: pull-to-refresh reloads the list', (tester) async {
    when(() => bloc.state).thenReturn(const ParentsListLoaded([]));
    await pump(tester);

    expect(find.byType(RefreshIndicator), findsOneWidget);
    await tester.fling(
      find.byKey(const Key('parents_list_empty')),
      const Offset(0, 400),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final refreshed = verify(
      () => bloc.add(captureAny(that: isA<ParentsListRefreshed>())),
    ).captured;
    expect(refreshed, hasLength(1));
    (refreshed.single as ParentsListRefreshed).done?.complete();
    await tester.pumpAndSettle();
  });

  group('remove from my list', () {
    late MockGetLinkedParents getLinkedParents;
    late MockUnlinkParent unlinkParent;

    setUp(() {
      registerFallbacks();
      getLinkedParents = MockGetLinkedParents();
      unlinkParent = MockUnlinkParent();
      when(() => getLinkedParents(any()))
          .thenAnswer((_) async => const Ok([tParentA, tParentB]));
    });

    Future<void> pumpReal(WidgetTester tester) async {
      await tester.pumpWidget(
        wrapWithApp(
          ParentsListPage(
            bloc: ParentsListBloc(
              getLinkedParents: getLinkedParents,
              unlinkParent: unlinkParent,
            ),
            permissionBloc: permissionBlocWith(),
            openScanner: (_) async => null,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> openDialog(
      WidgetTester tester,
      ParentProfileSummary parent,
    ) async {
      await tester.tap(find.byKey(Key('parent_card_menu_${parent.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('parent_unlink_${parent.id}')));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'the overflow item opens a dialog with a red «إزالة من قائمتي» and «إلغاء»',
      (tester) async {
        await pumpReal(tester);
        await tester.tap(find.byKey(Key('parent_card_menu_${tParentA.id}')));
        await tester.pumpAndSettle();
        expect(find.text('إزالة من قائمتي'), findsOneWidget);
        await tester.tap(find.byKey(Key('parent_unlink_${tParentA.id}')));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('إزالة الوالدة من قائمتك؟'), findsOneWidget);
        expect(
          find.text(
            'بياناته تبقى محفوظة، وتقدر ترجع تربطه بمسح الكود من جهازه.',
          ),
          findsOneWidget,
        );
        expect(find.text('إلغاء'), findsOneWidget);
        final confirm = tester.widget<FilledButton>(
          find.byKey(const Key('unlink_confirm')),
        );
        expect(confirm.style?.backgroundColor?.resolve({}), AppColors.danger);
        expect(
          find.descendant(
            of: find.byKey(const Key('unlink_confirm')),
            matching: find.text('إزالة من قائمتي'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('confirm calls the API and removes the card', (tester) async {
      when(() => unlinkParent(any())).thenAnswer((_) async => const Ok(null));
      await pumpReal(tester);
      await openDialog(tester, tParentA);

      await tester.tap(find.byKey(const Key('unlink_confirm')));
      await tester.pumpAndSettle();

      verify(() => unlinkParent(tParentA.id)).called(1);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(Key('parent_card_${tParentA.id}')), findsNothing);
      expect(find.byKey(Key('parent_card_${tParentB.id}')), findsOneWidget);
    });

    testWidgets('cancel keeps the card and makes no API call', (tester) async {
      await pumpReal(tester);
      await openDialog(tester, tParentA);

      await tester.tap(find.byKey(const Key('unlink_cancel')));
      await tester.pumpAndSettle();

      verifyNever(() => unlinkParent(any()));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(Key('parent_card_${tParentA.id}')), findsOneWidget);
    });

    testWidgets(
      'a failure keeps the card and shows the snackbar, also on a repeat',
      (tester) async {
        when(() => unlinkParent(any()))
            .thenAnswer((_) async => const Err(NetworkFailure()));
        await pumpReal(tester);

        for (var i = 0; i < 2; i++) {
          await openDialog(tester, tParentA);
          await tester.tap(find.byKey(const Key('unlink_confirm')));
          await tester.pump();
          await tester.pump();

          expect(
            find.text('ما قدرنا نشيله من القائمة. حاول مرة ثانية.'),
            findsOneWidget,
          );
          expect(find.byKey(Key('parent_card_${tParentA.id}')), findsOneWidget);
          await tester.pumpAndSettle(const Duration(seconds: 5));
        }
        verify(() => unlinkParent(tParentA.id)).called(2);
      },
    );

    testWidgets('404 counts as removed', (tester) async {
      when(() => unlinkParent(any()))
          .thenAnswer((_) async => const Err(NotFoundFailure()));
      await pumpReal(tester);
      await openDialog(tester, tParentB);
      await tester.tap(find.byKey(const Key('unlink_confirm')));
      await tester.pumpAndSettle();

      expect(find.byKey(Key('parent_card_${tParentB.id}')), findsNothing);
      expect(
        find.text('ما قدرنا نشيله من القائمة. حاول مرة ثانية.'),
        findsNothing,
      );
    });
  });

  testWidgets('the list reloads after every return from the detail', (
    tester,
  ) async {
    when(() => bloc.state)
        .thenReturn(const ParentsListLoaded([tParentA, tParentB]));
    final back = Completer<void>();
    await tester.pumpWidget(
      wrapWithApp(
        ParentsListPage(
          bloc: bloc,
          permissionBloc: permissionBlocWith(),
          openDetail: (_, _) => back.future,
          openScanner: (_) async => null,
        ),
      ),
    );

    await tester.tap(find.text('الوالدة'));
    await tester.pump();
    verifyNever(() => bloc.add(any(that: isA<ParentsListRefreshed>())));

    back.complete();
    await tester.pumpAndSettle();
    verify(() => bloc.add(any(that: isA<ParentsListRefreshed>()))).called(1);
  });

  group('notification permission', () {
    late FakeNotificationPermissionSource source;
    late FakeAppSettingsOpener settings;

    setUp(() {
      source = FakeNotificationPermissionSource(granted: false);
      settings = FakeAppSettingsOpener();
    });

    Future<void> pumpWithPermission(
      WidgetTester tester, {
      ParentProfileSummary? scanResult,
    }) async {
      await tester.pumpWidget(
        wrapWithApp(
          ParentsListPage(
            bloc: bloc,
            permissionBloc: NotificationPermissionBloc(
              source: source,
              settings: settings,
            ),
            openDetail: (_, _) async {},
            openScanner: (_) async => scanResult,
          ),
        ),
      );
      await tester.pump();
    }

    for (final state in const <ParentsListState>[
      ParentsListLoading(),
      ParentsListFailed(),
      ParentsListLoaded([]),
      ParentsListLoaded([tParentA]),
    ]) {
      testWidgets(
        'missing: one-sentence hint and «افتح الإعدادات» above ${state.runtimeType}',
        (tester) async {
          when(() => bloc.state).thenReturn(state);
          await pumpWithPermission(tester);

          expect(
            find.byKey(const Key('notification_permission_hint')),
            findsOneWidget,
          );
          expect(
            find.text('اسمح بالإشعارات عشان يوصلك تنبيه إذا فاتت جرعة.'),
            findsOneWidget,
          );
          expect(find.text('افتح الإعدادات'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'the settings button opens the system settings and is at least 48 dp',
      (tester) async {
        when(() => bloc.state).thenReturn(const ParentsListLoaded([]));
        await pumpWithPermission(tester);

        final button = find.byKey(
          const Key('notification_permission_open_settings'),
        );
        expect(
          tester.getSize(button).height,
          greaterThanOrEqualTo(AppSpacing.touchMin),
        );
        await tester.tap(button);
        await tester.pump();

        expect(settings.opened, 1);
      },
    );

    testWidgets('granted: no hint', (tester) async {
      source.granted = true;
      when(() => bloc.state).thenReturn(const ParentsListLoaded([]));
      await pumpWithPermission(tester);

      expect(
        find.byKey(const Key('notification_permission_hint')),
        findsNothing,
      );
    });

    testWidgets('a resume rechecks: granted in the settings hides the hint', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(const ParentsListLoaded([]));
      await pumpWithPermission(tester);
      expect(
        find.byKey(const Key('notification_permission_hint')),
        findsOneWidget,
      );

      source.granted = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      expect(
        find.byKey(const Key('notification_permission_hint')),
        findsNothing,
      );
    });

    testWidgets('the first link asks once; a granted answer hides the hint', (
      tester,
    ) async {
      when(() => bloc.state).thenReturn(const ParentsListLoaded([]));
      await pumpWithPermission(tester, scanResult: tParentA);

      await tester.tap(find.text('إضافة والد'));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(source.requests, 1);
      expect(
        find.byKey(const Key('notification_permission_hint')),
        findsNothing,
      );

      await tester.tap(find.text('إضافة والد'));
      await tester.pump();
      await tester.pump();
      expect(source.requests, 1);
    });

    testWidgets('no link: no prompt', (tester) async {
      when(() => bloc.state).thenReturn(const ParentsListLoaded([]));
      await pumpWithPermission(tester);

      await tester.tap(find.text('إضافة والد'));
      await tester.pump();

      expect(source.requests, 0);
    });
  });
}
