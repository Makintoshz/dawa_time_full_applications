import 'package:app/src/features/board/domain/entities/dose_status.dart';
import 'package:app/src/features/board/domain/entities/today_summary.dart';
import 'package:app/src/features/board/presentation/widgets/status_chip.dart';
import 'package:app/src/features/pairing/domain/entities/parent_profile_summary.dart';
import 'package:app/src/features/parents/presentation/bloc/parents_list_bloc.dart';
import 'package:app/src/features/parents/presentation/pages/parents_list_page.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/escalation_fakes.dart';
import '../../../../helpers/pump_app.dart';

class _MockParentsListBloc extends MockBloc<ParentsListEvent, ParentsListState>
    implements ParentsListBloc {}

const _missed = ParentProfileSummary(
  id: 'p1',
  displayName: 'الوالدة',
  today: TodaySummary(taken: 0, total: 2, worst: DoseStatus.missed),
);
const _none = ParentProfileSummary(
  id: 'p2',
  displayName: 'الوالد',
  today: TodaySummary(taken: 0, total: 0),
);
const _absent = ParentProfileSummary(id: 'p3', displayName: 'الجدة');

void main() {
  late _MockParentsListBloc bloc;

  setUpAll(() => registerFallbackValue(const ParentsListRequested()));

  setUp(() => bloc = _MockParentsListBloc());

  Future<void> pump(WidgetTester tester, {Locale locale = const Locale('ar')}) {
    when(() => bloc.state)
        .thenReturn(const ParentsListLoaded([_missed, _none, _absent]));
    return tester.pumpWidget(
      wrapWithApp(
        ParentsListPage(
          bloc: bloc,
          permissionBloc: permissionBlocWith(),
          openDetail: (_, _) async {},
          openScanner: (_) async => null,
        ),
        locale: locale,
      ),
    );
  }

  testWidgets(
    'progress with locale digits and the worst chip; empty day without chip; no summary → name only',
    (tester) async {
      await pump(tester);

      final missed = find.byKey(const Key('parent_card_p1'));
      expect(
        find.descendant(of: missed, matching: find.text('٠ من ٢')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: missed, matching: find.byType(StatusChip)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: missed, matching: find.text('فاته')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: missed, matching: find.byIcon(Icons.close)),
        findsOneWidget,
      );

      final none = find.byKey(const Key('parent_card_p2'));
      expect(
        find.descendant(of: none, matching: find.text('ما فيه أدوية اليوم')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: none, matching: find.byType(StatusChip)),
        findsNothing,
      );

      final absent = find.byKey(const Key('parent_card_p3'));
      expect(
        find.descendant(of: absent, matching: find.text('الجدة')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: absent,
          matching: find.byKey(const Key('parent_card_today_p3')),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: absent, matching: find.byType(StatusChip)),
        findsNothing,
      );
    },
  );

  testWidgets('English: Western digits', (tester) async {
    await pump(tester, locale: const Locale('en'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 2'), findsOneWidget);
    expect(find.text('Missed'), findsOneWidget);
    expect(find.text('No doses today'), findsOneWidget);
  });

  testWidgets('card and its menu are at least 48 dp', (tester) async {
    await pump(tester);
    for (final id in ['p1', 'p2', 'p3']) {
      final card = tester.getSize(find.byKey(Key('parent_card_open_$id')));
      expect(card.height, greaterThanOrEqualTo(48));
      final menu = tester.getSize(find.byKey(Key('parent_card_menu_$id')));
      expect(menu.height, greaterThanOrEqualTo(48));
      expect(menu.width, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('the unlink menu works as before', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('parent_card_menu_p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('parent_unlink_p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unlink_confirm')));
    await tester.pumpAndSettle();
    verify(() => bloc.add(const ParentUnlinkRequested('p1'))).called(1);
  });

  testWidgets('resume reloads the list once', (tester) async {
    await pump(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    verify(() => bloc.add(any(that: isA<ParentsListRefreshed>()))).called(1);
  });
}
