import 'dart:async';

import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/board/domain/entities/today_board.dart';
import 'package:app/src/features/board/presentation/bloc/today_board_bloc.dart';
import 'package:app/src/features/escalation/domain/entities/dose_missed_signal.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockGetTodayBoard getBoard;
  late StreamController<DoseMissedSignal> signals;

  setUp(() {
    getBoard = MockGetTodayBoard();
    signals = StreamController<DoseMissedSignal>.broadcast();
    when(() => getBoard(any())).thenAnswer((_) async => Ok(tBoard));
  });

  tearDown(() => signals.close());

  TodayBoardBloc build({bool withSignals = false}) => TodayBoardBloc(
    getTodayBoard: getBoard,
    profileId: '01JPROFILEA',
    doseMissed: withSignals ? signals.stream : null,
  );

  blocTest<TodayBoardBloc, TodayBoardState>(
    'open: skeleton, then the rows of this profile',
    build: build,
    act: (bloc) => bloc.add(const TodayBoardRequested()),
    expect: () => [TodayBoardLoaded(tBoard)],
    verify: (bloc) {
      expect(bloc.state, TodayBoardLoaded(tBoard));
      verify(() => getBoard('01JPROFILEA')).called(1);
    },
  );

  test('the initial state is the skeleton', () {
    expect(build().state, const TodayBoardLoading());
  });

  blocTest<TodayBoardBloc, TodayBoardState>(
    'pull keeps the rows while loading and completes done',
    build: build,
    seed: () => const TodayBoardLoaded(tEmptyBoard),
    act: (bloc) async {
      final done = Completer<void>();
      bloc.add(TodayBoardRefreshed(done: done));
      await done.future;
    },
    expect: () => [TodayBoardLoaded(tBoard)],
    verify: (_) => verify(() => getBoard(any())).called(1),
  );

  blocTest<TodayBoardBloc, TodayBoardState>(
    'retry shows the skeleton again',
    build: build,
    seed: () => const TodayBoardFailed(),
    act: (bloc) => bloc.add(const TodayBoardRequested()),
    expect: () => [const TodayBoardLoading(), TodayBoardLoaded(tBoard)],
  );

  blocTest<TodayBoardBloc, TodayBoardState>(
    'one dose_missed = one reload',
    build: () => build(withSignals: true),
    seed: () => const TodayBoardLoaded(tEmptyBoard),
    act: (bloc) async {
      signals.add(
        const DoseMissedSignal(profileId: '01JPROFILEA', eventId: 'e1'),
      );
      await Future<void>.delayed(Duration.zero);
    },
    expect: () => [TodayBoardLoaded(tBoard)],
    verify: (_) => verify(() => getBoard(any())).called(1),
  );

  test('close cancels the dose_missed subscription', () async {
    final bloc = build(withSignals: true);
    expect(signals.hasListener, isTrue);
    await bloc.close();
    expect(signals.hasListener, isFalse);
  });

  blocTest<TodayBoardBloc, TodayBoardState>(
    'a reload without network keeps the rows, flagged offline; the next success clears it',
    build: build,
    seed: () => TodayBoardLoaded(tBoard),
    act: (bloc) async {
      when(() => getBoard(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
      final first = Completer<void>();
      bloc.add(TodayBoardRefreshed(done: first));
      await first.future;
      when(() => getBoard(any()))
          .thenAnswer((_) async => const Ok(tEmptyBoard));
      final second = Completer<void>();
      bloc.add(TodayBoardRefreshed(done: second));
      await second.future;
    },
    expect: () => [
      TodayBoardLoaded(tBoard, offline: true),
      const TodayBoardLoaded(tEmptyBoard),
    ],
  );

  blocTest<TodayBoardBloc, TodayBoardState>(
    'a reload with a server error keeps the rows without a banner',
    build: build,
    seed: () => TodayBoardLoaded(tBoard),
    act: (bloc) {
      when(() => getBoard(any()))
          .thenAnswer((_) async => const Err(ServerFailure()));
      bloc.add(const TodayBoardRefreshed());
    },
    expect: () => const <TodayBoardState>[],
  );

  blocTest<TodayBoardBloc, TodayBoardState>(
    'a server error after an offline reload keeps the rows and clears the offline banner',
    build: build,
    seed: () => TodayBoardLoaded(tBoard, offline: true),
    act: (bloc) {
      when(() => getBoard(any()))
          .thenAnswer((_) async => const Err(ServerFailure()));
      bloc.add(const TodayBoardRefreshed());
    },
    expect: () => [TodayBoardLoaded(tBoard)],
  );

  blocTest<TodayBoardBloc, TodayBoardState>(
    'a first load with a server error: the failure view',
    build: build,
    act: (bloc) {
      when(() => getBoard(any()))
          .thenAnswer((_) async => const Err(ServerFailure()));
      bloc.add(const TodayBoardRequested());
    },
    expect: () => [const TodayBoardFailed()],
  );

  blocTest<TodayBoardBloc, TodayBoardState>(
    'a first load without network: the failure view flagged network',
    build: build,
    act: (bloc) {
      when(() => getBoard(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
      bloc.add(const TodayBoardRequested());
    },
    expect: () => [const TodayBoardFailed(network: true)],
  );

  blocTest<TodayBoardBloc, TodayBoardState>(
    'a 404 is link lost',
    build: build,
    seed: () => TodayBoardLoaded(tBoard),
    act: (bloc) {
      when(() => getBoard(any()))
          .thenAnswer((_) async => const Err(NotFoundFailure()));
      bloc.add(const TodayBoardRefreshed());
    },
    expect: () => [const TodayBoardLinkLost()],
  );

  blocTest<TodayBoardBloc, TodayBoardState>(
    'a newer load cancels the one in flight',
    build: build,
    seed: () => const TodayBoardLoaded(tEmptyBoard),
    act: (bloc) async {
      final slow = Completer<Result<TodayBoard>>();
      when(() => getBoard(any())).thenAnswer((_) => slow.future);
      bloc.add(const TodayBoardRefreshed());
      await Future<void>.delayed(Duration.zero);
      when(() => getBoard(any())).thenAnswer((_) async => Ok(tBoard));
      bloc.add(const TodayBoardRefreshed());
      await Future<void>.delayed(Duration.zero);
      slow.complete(const Ok(tEmptyBoard));
    },
    expect: () => [TodayBoardLoaded(tBoard)],
  );
}
