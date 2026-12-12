import 'dart:typed_data';

import 'package:app/src/core/constants/colors.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/widgets/pill_placeholder.dart';
import 'package:app/src/features/board/domain/entities/dose_status.dart';
import 'package:app/src/features/board/domain/entities/today_board.dart';
import 'package:app/src/features/board/presentation/bloc/today_board_bloc.dart';
import 'package:app/src/features/board/presentation/widgets/board_thumb.dart';
import 'package:app/src/features/board/presentation/widgets/status_chip.dart';
import 'package:app/src/features/board/presentation/widgets/today_board_view.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';
import '../../../../helpers/pump_app.dart';

class _MockTodayBoardBloc extends MockBloc<TodayBoardEvent, TodayBoardState>
    implements TodayBoardBloc {}

final _png = Uint8List.fromList(const [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

void main() {
  late _MockTodayBoardBloc bloc;
  late List<String> photoCalls;

  setUpAll(() => registerFallbackValue(const TodayBoardRequested()));

  setUp(() {
    bloc = _MockTodayBoardBloc();
    photoCalls = [];
  });

  Future<Result<Uint8List>> failingLoader(String medicineId) async {
    photoCalls.add(medicineId);
    return const Err(NetworkFailure());
  }

  Future<void> pump(
    WidgetTester tester,
    TodayBoardState state, {
    Locale locale = const Locale('ar'),
    BoardPhotoLoader? loader,
  }) {
    when(() => bloc.state).thenReturn(state);
    return tester.pumpWidget(
      wrapWithApp(
        Scaffold(
          body: BlocProvider<TodayBoardBloc>.value(
            value: bloc,
            child: TodayBoardView(photoLoader: loader ?? failingLoader),
          ),
        ),
        locale: locale,
      ),
    );
  }

  testWidgets('first load: skeleton rows', (tester) async {
    await pump(tester, const TodayBoardLoading());
    expect(find.byKey(const Key('board_skeleton')), findsOneWidget);
  });

  testWidgets(
    'one row per status: time, thumb, name + dose, chip in status order',
    (tester) async {
      await pump(tester, TodayBoardLoaded(tBoard));
      await tester.pumpAndSettle();

      final rows = find
          .byType(Container)
          .evaluate()
          .where((e) => '${e.widget.key}'.contains('dose_row_01J'));
      expect(rows.length, 4);

      final row = find.byKey(const Key('dose_row_01JEVENT1'));
      for (final finder in [
        find.text('٨:٠٠'),
        find.byType(PillPlaceholder),
        find.text('دواء الضغط'),
        find.text('حبة واحدة'),
        find.byType(StatusChip),
      ]) {
        expect(find.descendant(of: row, matching: finder), findsOneWidget);
      }
      final time = tester.getCenter(
        find.descendant(of: row, matching: find.text('٨:٠٠')),
      );
      final thumb = tester.getCenter(
        find.descendant(of: row, matching: find.byType(PillPlaceholder)),
      );
      final name = tester.getCenter(
        find.descendant(of: row, matching: find.text('دواء الضغط')),
      );
      final chip = tester.getCenter(
        find.descendant(of: row, matching: find.byType(StatusChip)),
      );
      expect(time.dx, greaterThan(thumb.dx));
      expect(thumb.dx, greaterThan(name.dx));
      expect(name.dx, greaterThan(chip.dx));
      expect(
        tester.getSize(
          find.descendant(of: row, matching: find.byType(PillPlaceholder)),
        ),
        const Size(48, 48),
      );

      expect(
        find.descendant(of: row, matching: find.text('فاته')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.byIcon(Icons.close)),
        findsOneWidget,
      );
      final late = find.byKey(const Key('dose_row_01JEVENT2'));
      expect(
        find.descendant(of: late, matching: find.text('أخذه متأخر')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: late, matching: find.byIcon(Icons.check)),
        findsOneWidget,
      );
      final taken = find.byKey(const Key('dose_row_01JEVENT3'));
      expect(
        find.descendant(of: taken, matching: find.text('أخذه')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: taken, matching: find.byIcon(Icons.check)),
        findsOneWidget,
      );
      final pending = find.byKey(const Key('dose_row_01JEVENT4'));
      expect(
        find.descendant(of: pending, matching: find.text('باقي')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: pending,
          matching: find.byIcon(Icons.hourglass_top),
        ),
        findsOneWidget,
      );

      for (final id in ['01JEVENT1', '01JEVENT2', '01JEVENT3', '01JEVENT4']) {
        expect(
          tester.getSize(find.byKey(Key('dose_row_$id'))).height,
          greaterThanOrEqualTo(48),
        );
      }
    },
  );

  testWidgets(
    'chip colors: taken and taken late share the taken tokens; pill radius',
    (tester) async {
      await pump(tester, TodayBoardLoaded(tBoard));
      BoxDecoration decoration(DoseStatus status) =>
          tester
                  .widget<Container>(
                    find.byKey(Key('status_chip_${status.apiValue}')),
                  )
                  .decoration!
              as BoxDecoration;

      expect(decoration(DoseStatus.taken).color, AppColors.statusTakenBg);
      expect(decoration(DoseStatus.takenLate).color, AppColors.statusTakenBg);
      expect(decoration(DoseStatus.pending).color, AppColors.statusPendingBg);
      expect(decoration(DoseStatus.missed).color, AppColors.statusMissedBg);
      expect(
        decoration(DoseStatus.missed).borderRadius,
        BorderRadius.circular(AppRadius.full),
      );
      expect(
        tester.widget<Text>(find.text('فاته')).style!.color,
        AppColors.statusMissed,
      );
      expect(
        tester.widget<Text>(find.text('أخذه متأخر')).style!.color,
        AppColors.statusTaken,
      );
    },
  );

  testWidgets('each chip announces its word, not its icon', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, TodayBoardLoaded(tBoard));

    for (final (status, word) in [
      (DoseStatus.taken, 'أخذه'),
      (DoseStatus.pending, 'باقي'),
      (DoseStatus.missed, 'فاته'),
      (DoseStatus.takenLate, 'أخذه متأخر'),
    ]) {
      final chip = find.byKey(Key('status_chip_${status.apiValue}'));
      final node = tester.getSemantics(chip);
      expect(node.label, word);
      var children = 0;
      node.visitChildren((_) {
        children++;
        return true;
      });
      expect(children, 0, reason: 'icon and text are merged away');
    }
    semantics.dispose();
  });

  testWidgets(
    'times: Arabic-Indic digits in ar, Western in en; a malformed time stays raw',
    (tester) async {
      final odd = BoardDose(
        eventId: 'odd',
        medicineId: 'm',
        name: 'x',
        dose: 'y',
        hasPhoto: false,
        time: '8h',
        scheduledAt: DateTime.utc(2026, 12, 7),
        status: DoseStatus.pending,
      );
      final board = TodayBoard(
        date: '2026-12-07',
        timezone: 'Asia/Riyadh',
        doses: [tBoardDoses.first, odd],
      );

      await pump(tester, TodayBoardLoaded(board));
      expect(find.text('٨:٠٠'), findsOneWidget);
      expect(find.text('8h'), findsOneWidget);

      await pump(tester, TodayBoardLoaded(board), locale: const Locale('en'));
      await tester.pumpAndSettle();
      expect(find.text('8:00'), findsOneWidget);
      expect(find.text('Missed'), findsOneWidget);
    },
  );

  testWidgets(
    'thumb: placeholder without a photo (no load), on a load error, and on an undecodable photo',
    (tester) async {
      await pump(tester, TodayBoardLoaded(tBoard));
      await tester.pumpAndSettle();
      expect(photoCalls, ['01JMEDICINE2']);
      expect(find.byType(PillPlaceholder), findsNWidgets(4));

      await pump(
        tester,
        TodayBoardLoaded(tBoard),
        loader: (_) async => Ok(Uint8List.fromList([1, 2, 3])),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PillPlaceholder), findsNWidgets(4));
    },
  );

  testWidgets('thumb: a photo shows the image', (tester) async {
    await tester.runAsync(() async {
      await pump(
        tester,
        TodayBoardLoaded(tBoard),
        loader: (_) async => Ok(_png),
      );
      await tester.pump();
    });
    expect(find.byKey(const Key('medicine_photo_image')), findsOneWidget);
  });

  testWidgets('a reload with the same rows does not refetch the photo', (
    tester,
  ) async {
    whenListen(
      bloc,
      Stream.fromIterable([TodayBoardLoaded(tBoard, offline: true)]),
      initialState: TodayBoardLoaded(tBoard),
    );
    await tester.pumpWidget(
      wrapWithApp(
        Scaffold(
          body: BlocProvider<TodayBoardBloc>.value(
            value: bloc,
            child: TodayBoardView(photoLoader: failingLoader),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(photoCalls, ['01JMEDICINE2']);
  });

  testWidgets('empty: «ما فيه أدوية اليوم», and pull still reloads', (
    tester,
  ) async {
    await pump(tester, const TodayBoardLoaded(tEmptyBoard));
    expect(find.text('ما فيه أدوية اليوم'), findsOneWidget);

    await tester.fling(
      find.byKey(const Key('board_list')),
      const Offset(0, 400),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    verify(() => bloc.add(any(that: isA<TodayBoardRefreshed>()))).called(1);
  });

  testWidgets('pull on the rows reloads once', (tester) async {
    await pump(tester, TodayBoardLoaded(tBoard));
    await tester.fling(
      find.byKey(const Key('board_list')),
      const Offset(0, 400),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    verify(() => bloc.add(any(that: isA<TodayBoardRefreshed>()))).called(1);
  });

  testWidgets(
    'failure: neutral message and «حاول مرة ثانية» (≥ 48 dp) that retries with the skeleton',
    (tester) async {
      await pump(tester, const TodayBoardFailed());

      final message = tester.widget<Text>(
        find.byKey(const Key('board_failure')),
      );
      expect(message.data, 'ما قدرنا نجيب جرعات اليوم. حاول مرة ثانية.');
      expect(message.style!.color, AppColors.inkPrimary);
      expect(find.text('حاول مرة ثانية'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('board_retry'))).height,
        greaterThanOrEqualTo(48),
      );

      await tester.tap(find.byKey(const Key('board_retry')));
      verify(() => bloc.add(const TodayBoardRequested())).called(1);
    },
  );
}
