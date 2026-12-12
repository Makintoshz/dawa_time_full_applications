import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../../escalation/domain/entities/dose_missed_signal.dart';
import '../../domain/entities/today_board.dart';
import '../../domain/usecases/get_today_board.dart';

sealed class TodayBoardEvent extends Equatable {
  const TodayBoardEvent();

  @override
  List<Object?> get props => const [];
}

final class TodayBoardRequested extends TodayBoardEvent {
  const TodayBoardRequested();
}

final class TodayBoardRefreshed extends TodayBoardEvent {
  const TodayBoardRefreshed({this.done});

  final Completer<void>? done;
}

sealed class TodayBoardState extends Equatable {
  const TodayBoardState();

  @override
  List<Object?> get props => const [];
}

final class TodayBoardLoading extends TodayBoardState {
  const TodayBoardLoading();
}

final class TodayBoardLoaded extends TodayBoardState {
  const TodayBoardLoaded(this.board, {this.offline = false});

  final TodayBoard board;

  final bool offline;

  @override
  List<Object?> get props => [board, offline];
}

final class TodayBoardFailed extends TodayBoardState {
  const TodayBoardFailed({this.network = false});

  final bool network;

  @override
  List<Object?> get props => [network];
}

final class TodayBoardLinkLost extends TodayBoardState {
  const TodayBoardLinkLost();
}

class TodayBoardBloc extends Bloc<TodayBoardEvent, TodayBoardState> {
  TodayBoardBloc({
    required this._getTodayBoard,
    required this.profileId,
    Stream<DoseMissedSignal>? doseMissed,
  }) : super(const TodayBoardLoading()) {
    on<TodayBoardEvent>(_onLoad, transformer: restartable());
    _signals = doseMissed?.listen((_) => add(const TodayBoardRefreshed()));
  }

  final GetTodayBoard _getTodayBoard;
  final String profileId;
  StreamSubscription<DoseMissedSignal>? _signals;

  Future<void> _onLoad(
    TodayBoardEvent event,
    Emitter<TodayBoardState> emit,
  ) async {
    final done = switch (event) {
      TodayBoardRefreshed(:final done) => done,
      TodayBoardRequested() => null,
    };
    try {
      final showSkeleton =
          event is TodayBoardRequested || state is! TodayBoardLoaded;
      if (showSkeleton && state is! TodayBoardLoading) {
        emit(const TodayBoardLoading());
      }
      final result = await _getTodayBoard(profileId);
      if (emit.isDone) return;
      final current = state;
      switch (result) {
        case Ok(:final value):
          emit(TodayBoardLoaded(value));
        case Err(failure: NotFoundFailure()):
          emit(const TodayBoardLinkLost());
        case Err(failure: NetworkFailure()):
          emit(
            current is TodayBoardLoaded
                ? TodayBoardLoaded(current.board, offline: true)
                : const TodayBoardFailed(network: true),
          );
        case Err():
          emit(
            current is TodayBoardLoaded
                ? TodayBoardLoaded(current.board)
                : const TodayBoardFailed(),
          );
      }
    } finally {
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  @override
  Future<void> close() async {
    await _signals?.cancel();
    return super.close();
  }
}
