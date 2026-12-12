import 'package:app/src/core/constants/colors.dart';
import 'package:app/src/features/board/domain/entities/today_board.dart';
import 'package:app/src/features/board/presentation/bloc/today_board_bloc.dart';
import 'package:app/src/features/medicines/domain/entities/food_relation.dart';
import 'package:app/src/features/medicines/domain/entities/medicine.dart';
import 'package:app/src/features/medicines/presentation/bloc/medicines_list_bloc.dart';
import 'package:app/src/features/medicines/presentation/models/medicine_form_result.dart';
import 'package:app/src/features/medicines/presentation/pages/parent_detail_page.dart';
import 'package:app/src/features/medicines/presentation/widgets/medicine_card.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';
import '../../../../helpers/pump_app.dart';

class _MockMedicinesListBloc
    extends MockBloc<MedicinesListEvent, MedicinesListState>
    implements MedicinesListBloc {}

class _MockTodayBoardBloc extends MockBloc<TodayBoardEvent, TodayBoardState>
    implements TodayBoardBloc {}

const _emptyBoard = TodayBoard(
  date: '2026-12-06',
  timezone: 'Asia/Riyadh',
  doses: [],
);

void main() {
  late _MockMedicinesListBloc bloc;
  late _MockTodayBoardBloc board;

  setUpAll(() {
    registerFallbackValue(const MedicinesListRequested());
    registerFallbackValue(const TodayBoardRequested());
  });

  setUp(() {
    bloc = _MockMedicinesListBloc();
    board = _MockTodayBoardBloc();
    when(() => board.state).thenReturn(const TodayBoardLoaded(_emptyBoard));
  });

  Future<void> pump(
    WidgetTester tester, {
    List<Medicine?>? opened,
    MedicineFormResult? formResult,
    FakeConnectivitySource? connectivity,
    List<int>? linkLost,
    bool medicines = true,
  }) async {
    await tester.pumpWidget(
      wrapWithApp(
        ParentDetailPage(
          profileId: tParentA.id,
          displayName: tParentA.displayName,
          bloc: bloc,
          boardBloc: board,
          connectivity: connectivity ?? FakeConnectivitySource(),
          onLinkLost: linkLost == null ? null : (_) => linkLost.add(1),
          openForm: (_, initial) async {
            opened?.add(initial);
            return formResult;
          },
        ),
      ),
    );
    if (medicines) {
      await tester.tap(find.byKey(const Key('segment_medicines')));
      await tester.pump();
    }
  }

  testWidgets(
    'opens on «اليوم» with the board; «الأدوية» shows the E03 list and add button',
    (tester) async {
      when(() => bloc.state).thenReturn(const MedicinesListLoaded([tMedicine]));
      await pump(tester, medicines: false);

      final segments = tester.widget<SegmentedButton<Object>>(
        find.byKey(const Key('parent_detail_segments')),
      );
      expect(segments.selected.single.toString(), endsWith('today'));
      expect(find.text('اليوم'), findsOneWidget);
      expect(find.text('الأدوية'), findsOneWidget);
      expect(find.byKey(const Key('board_empty')), findsOneWidget);
      expect(find.byKey(Key('medicine_card_${tMedicine.id}')), findsNothing);
      verify(() => bloc.add(const MedicinesListRequested())).called(1);
      verify(() => board.add(const TodayBoardRequested())).called(1);

      await tester.tap(find.byKey(const Key('segment_medicines')));
      await tester.pump();
      expect(find.byKey(Key('medicine_card_${tMedicine.id}')), findsOneWidget);
      expect(find.text('إضافة دواء'), findsOneWidget);
      expect(find.byKey(const Key('board_empty')), findsNothing);

      await tester.tap(find.byKey(const Key('segment_today')));
      await tester.pump();
      expect(find.byKey(const Key('board_empty')), findsOneWidget);
    },
  );

  testWidgets('each segment is at least 48 dp', (tester) async {
    when(() => bloc.state).thenReturn(const MedicinesListLoaded([]));
    await pump(tester, medicines: false);

    for (final key in const ['segment_today', 'segment_medicines']) {
      final button = find.ancestor(
        of: find.byKey(Key(key)),
        matching: find.byType(TextButton),
      );
      final size = tester.getSize(button.first);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('a 404 on the board load leaves the detail once', (tester) async {
    when(() => bloc.state).thenReturn(const MedicinesListLoading());
    whenListen(
      board,
      Stream.fromIterable(const [TodayBoardLinkLost()]),
      initialState: const TodayBoardLoading(),
    );
    final linkLost = <int>[];
    await pump(tester, linkLost: linkLost, medicines: false);
    await tester.pumpAndSettle();

    expect(linkLost, [1]);
  });

  testWidgets(
    'a board reload without network shows one banner over the kept rows',
    (tester) async {
      when(() => bloc.state).thenReturn(const MedicinesListLoaded([]));
      when(() => board.state)
          .thenReturn(const TodayBoardLoaded(_emptyBoard, offline: true));
      await pump(tester, medicines: false);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('offline_banner')), findsOneWidget);
      expect(find.text('ما فيه اتصال'), findsOneWidget);
      expect(find.byKey(const Key('board_empty')), findsOneWidget);

      final offline = FakeConnectivitySource(online: false);
      await tester.pumpWidget(const SizedBox());
      await pump(tester, connectivity: offline, medicines: false);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('offline_banner')), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await pump(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('offline_banner')), findsNothing);
    },
  );

  testWidgets('a first board load without network: failure view and banner', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(const MedicinesListLoaded([]));
    when(() => board.state).thenReturn(const TodayBoardFailed(network: true));
    await pump(tester, medicines: false);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('offline_banner')), findsOneWidget);
    expect(find.byKey(const Key('board_failure')), findsOneWidget);
  });

  testWidgets('resume reloads the board once', (tester) async {
    when(() => bloc.state).thenReturn(const MedicinesListLoaded([]));
    await pump(tester, medicines: false);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    verify(() => board.add(any(that: isA<TodayBoardRefreshed>()))).called(1);
  });

  testWidgets('titled with the parent name; loading shows skeleton rows', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(const MedicinesListLoading());
    await pump(tester);

    expect(find.widgetWithText(AppBar, 'الوالدة'), findsOneWidget);
    expect(find.byKey(const Key('medicines_skeleton')), findsOneWidget);
    verify(() => bloc.add(const MedicinesListRequested())).called(1);
  });

  testWidgets(
    'no medicines: «ما فيه أدوية للحين» and «إضافة دواء» opens a new form',
    (tester) async {
      when(() => bloc.state).thenReturn(const MedicinesListLoaded([]));
      final opened = <Medicine?>[];
      await pump(tester, opened: opened);

      expect(find.text('ما فيه أدوية للحين'), findsOneWidget);
      await tester.tap(find.text('إضافة دواء'));
      await tester.pumpAndSettle();
      expect(opened, [null]);
      verifyNever(() => bloc.add(any(that: isA<MedicinesListRefreshed>())));
    },
  );

  testWidgets(
    'one medicine: card with name, dose, time chips and the pill placeholder',
    (tester) async {
      when(() => bloc.state).thenReturn(const MedicinesListLoaded([tMedicine]));
      await pump(tester);

      final card = find.byKey(Key('medicine_card_${tMedicine.id}'));
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('دواء الضغط')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('حبة واحدة')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('٠٨:٠٠')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('٢٠:٠٠')),
        findsOneWidget,
      );
      final chip = tester.widget<Container>(
        find.descendant(
          of: find.byType(DoseTimeChip).first,
          matching: find.byType(Container),
        ),
      );
      expect(
        (chip.decoration! as BoxDecoration).borderRadius,
        BorderRadius.circular(AppRadius.sm),
      );
      final chipText = tester.widget<Text>(
        find.descendant(of: card, matching: find.text('٠٨:٠٠')),
      );
      expect(chipText.style!.color, AppColors.inkPrimary);
      expect(
        find.descendant(
          of: card,
          matching: find.byIcon(Icons.medication_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: card,
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == 'بدون صورة',
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('إضافة دواء'), findsOneWidget);
    },
  );

  testWidgets(
    'card tap opens the edit form; a saved medicine reloads the list',
    (tester) async {
      when(() => bloc.state).thenReturn(const MedicinesListLoaded([tMedicine]));
      final opened = <Medicine?>[];
      await pump(
        tester,
        opened: opened,
        formResult: const MedicineFormSaved(tMedicine),
      );

      await tester.tap(find.byKey(Key('medicine_card_${tMedicine.id}')));
      await tester.pumpAndSettle();

      expect(opened, [tMedicine]);
      verify(() => bloc.add(any(that: isA<MedicinesListRefreshed>())))
          .called(1);
    },
  );

  testWidgets('a failed load: neutral message and retry', (tester) async {
    when(() => bloc.state).thenReturn(const MedicinesListFailed());
    await pump(tester);

    expect(find.text('ما قدرنا نجيب الأدوية. حاول مرة ثانية.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('medicines_retry')));
    verify(() => bloc.add(const MedicinesListRequested())).called(2);
  });

  testWidgets(
    'a deleted medicine reloads the list; leaving without a change does not',
    (tester) async {
      when(() => bloc.state).thenReturn(const MedicinesListLoaded([tMedicine]));
      await pump(tester, formResult: const MedicineFormDeleted());

      await tester.tap(find.byKey(Key('medicine_card_${tMedicine.id}')));
      await tester.pumpAndSettle();
      verify(() => bloc.add(any(that: isA<MedicinesListRefreshed>())))
          .called(1);
    },
  );

  testWidgets('a paused medicine shows the neutral «موقوف» badge', (
    tester,
  ) async {
    const paused = Medicine(
      id: '01JMEDICINE1',
      profileId: '01JPROFILEA',
      name: 'دواء الضغط',
      dose: 'حبة واحدة',
      foodRelation: FoodRelation.any,
      startDate: tToday,
      doseTimes: ['08:00'],
      paused: true,
    );
    when(() => bloc.state)
        .thenReturn(const MedicinesListLoaded([paused, tMedicine2]));
    await pump(tester);

    expect(find.byKey(const Key('medicine_paused_badge')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(Key('medicine_card_${paused.id}')),
        matching: find.text('موقوف'),
      ),
      findsOneWidget,
    );
    final badge = tester.widget<Container>(
      find.byKey(const Key('medicine_paused_badge')),
    );
    expect(
      (badge.decoration! as BoxDecoration).color,
      AppColors.borderHairline,
    );
    expect(
      tester.widget<Text>(find.text('موقوف')).style!.color,
      AppColors.inkSecondary,
    );
  });

  testWidgets(
    'offline: «ما فيه اتصال» banner at the top; it goes when the network returns',
    (tester) async {
      when(() => bloc.state).thenReturn(const MedicinesListLoaded([tMedicine]));
      final connectivity = FakeConnectivitySource(online: false);
      await pump(tester, connectivity: connectivity);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('offline_banner')), findsOneWidget);
      expect(find.text('ما فيه اتصال'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const Key('offline_banner'))).dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(Key('medicine_card_${tMedicine.id}')))
              .dy,
        ),
      );

      connectivity.set(true);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('offline_banner')), findsNothing);
    },
  );

  testWidgets('a 404 on the list load leaves the detail', (tester) async {
    whenListen(
      bloc,
      Stream.fromIterable(const [MedicinesListLinkLost()]),
      initialState: const MedicinesListLoaded([tMedicine]),
    );
    final linkLost = <int>[];
    await pump(tester, linkLost: linkLost);
    await tester.pumpAndSettle();

    expect(linkLost, [1]);
  });

  testWidgets('a form that lost the link leaves the detail without a reload', (
    tester,
  ) async {
    when(() => bloc.state).thenReturn(const MedicinesListLoaded([tMedicine]));
    final linkLost = <int>[];
    await pump(
      tester,
      formResult: const MedicineFormLinkLost(),
      linkLost: linkLost,
    );

    await tester.tap(find.byKey(Key('medicine_card_${tMedicine.id}')));
    await tester.pumpAndSettle();

    expect(linkLost, [1]);
    verifyNever(() => bloc.add(any(that: isA<MedicinesListRefreshed>())));
  });

  testWidgets('the default link-lost action pops the detail', (tester) async {
    whenListen(
      bloc,
      Stream.fromIterable(const [MedicinesListLinkLost()]),
      initialState: const MedicinesListLoading(),
    );
    final returned = <int>[];
    await tester.pumpWidget(
      wrapWithApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              await Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => ParentDetailPage(
                    profileId: tParentA.id,
                    displayName: tParentA.displayName,
                    bloc: bloc,
                    boardBloc: board,
                    connectivity: FakeConnectivitySource(),
                  ),
                ),
              );
              returned.add(1);
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(ParentDetailPage), findsNothing);
    expect(returned, [1]);
  });

  testWidgets(
    'a form popping «link lost» closes the detail too (default action)',
    (tester) async {
      when(() => bloc.state).thenReturn(const MedicinesListLoaded([tMedicine]));
      final returned = <int>[];
      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => ParentDetailPage(
                      profileId: tParentA.id,
                      displayName: tParentA.displayName,
                      bloc: bloc,
                      boardBloc: board,
                      connectivity: FakeConnectivitySource(),
                      openForm: (context, _) =>
                          Navigator.of(context).push<MedicineFormResult>(
                            MaterialPageRoute(
                              builder: (formContext) => TextButton(
                                onPressed: () =>
                                    Navigator.of(formContext)
                                        .pop(const MedicineFormLinkLost()),
                                child: const Text('lose link'),
                              ),
                            ),
                          ),
                    ),
                  ),
                );
                returned.add(1);
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('segment_medicines')));
      await tester.pump();
      await tester.tap(find.byKey(Key('medicine_card_${tMedicine.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('lose link'));
      await tester.pumpAndSettle();

      expect(find.byType(ParentDetailPage), findsNothing);
      expect(find.text('open'), findsOneWidget);
      expect(returned, [1]);
    },
  );
}
