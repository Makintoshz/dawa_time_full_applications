import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/entities/pairing_code.dart';
import '../../domain/usecases/check_pairing_code.dart';
import '../../domain/usecases/issue_pairing_code.dart';

sealed class QrPanelEvent extends Equatable {
  const QrPanelEvent();

  @override
  List<Object?> get props => const [];
}

final class QrPanelStarted extends QrPanelEvent {
  const QrPanelStarted();
}

final class QrPanelRetried extends QrPanelEvent {
  const QrPanelRetried();
}

final class QrPanelPaused extends QrPanelEvent {
  const QrPanelPaused();
}

final class QrPanelResumed extends QrPanelEvent {
  const QrPanelResumed();
}

final class _QrPanelTicked extends QrPanelEvent {
  const _QrPanelTicked();
}

final class _QrPanelPollDue extends QrPanelEvent {
  const _QrPanelPollDue();
}

sealed class QrPanelState extends Equatable {
  const QrPanelState();

  @override
  List<Object?> get props => const [];
}

final class QrPanelLoading extends QrPanelState {
  const QrPanelLoading();
}

final class QrPanelShowing extends QrPanelState {
  const QrPanelShowing({required this.code, required this.refreshIn});

  final PairingCode code;

  final Duration refreshIn;

  @override
  List<Object?> get props => [code, refreshIn];
}

final class QrPanelFailed extends QrPanelState {
  const QrPanelFailed({this.revoked = false});

  final bool revoked;

  @override
  List<Object?> get props => [revoked];
}

final class QrPanelClaimed extends QrPanelState {
  const QrPanelClaimed(this.profileId);

  final String profileId;

  @override
  List<Object?> get props => [profileId];
}

class QrPanelBloc extends Bloc<QrPanelEvent, QrPanelState> {
  QrPanelBloc({
    required this._issue,
    required this._check,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super(const QrPanelLoading()) {
    on<QrPanelStarted>(_onIssue, transformer: droppable());
    on<QrPanelRetried>(_onIssue, transformer: droppable());
    on<QrPanelPaused>(_onPaused);
    on<QrPanelResumed>(_onResumed, transformer: droppable());
    on<_QrPanelTicked>(_onTicked);
    on<_QrPanelPollDue>(_onPollDue, transformer: droppable());
  }

  final IssuePairingCode _issue;
  final CheckPairingCode _check;
  final DateTime Function() _now;

  static const Duration refreshAfter = Duration(minutes: 4, seconds: 30);

  static const Duration refreshMargin = Duration(seconds: 30);
  static const Duration tick = Duration(seconds: 1);
  static const Duration pollEvery = Duration(seconds: 3);

  Timer? _ticker;
  Timer? _poller;
  bool _paused = false;

  DateTime? _refreshAt;

  Future<void> _onIssue(QrPanelEvent event, Emitter<QrPanelState> emit) async {
    _stopTimers();
    emit(const QrPanelLoading());
    await _issueCode(emit);
  }

  Future<void> _issueCode(Emitter<QrPanelState> emit) async {
    final result = await _issue(const NoParams());
    if (isClosed || state is QrPanelClaimed) return;
    result.fold((code) {
      final refreshIn = _refreshDelay(code);
      _refreshAt = _now().add(refreshIn);
      emit(QrPanelShowing(code: code, refreshIn: refreshIn));
      if (!_paused) _startTimers();
    }, (failure) => emit(QrPanelFailed(revoked: failure is AuthFailure)));
  }

  Duration _refreshDelay(PairingCode code) {
    final untilExpiry = code.expiresAt.difference(_now()) - refreshMargin;
    if (untilExpiry <= Duration.zero || untilExpiry > refreshAfter) {
      return refreshAfter;
    }
    return untilExpiry;
  }

  Duration _timeLeft() {
    final refreshAt = _refreshAt;
    return refreshAt == null ? Duration.zero : refreshAt.difference(_now());
  }

  Future<void> _onTicked(
    _QrPanelTicked event,
    Emitter<QrPanelState> emit,
  ) async {
    final current = state;
    if (current is! QrPanelShowing) return;
    final left = _timeLeft();
    if (left > Duration.zero) {
      emit(QrPanelShowing(code: current.code, refreshIn: left));
      return;
    }
    await _replace(current.code, emit);
  }

  Future<void> _replace(PairingCode old, Emitter<QrPanelState> emit) async {
    _stopTimers();
    emit(const QrPanelLoading());
    if (await _claimIfConsumed(old.id, emit)) return;
    if (isClosed) return;
    await _issueCode(emit);
  }

  void _onPaused(QrPanelPaused event, Emitter<QrPanelState> emit) {
    _paused = true;
    _stopTimers();
  }

  Future<void> _onResumed(
    QrPanelResumed event,
    Emitter<QrPanelState> emit,
  ) async {
    if (!_paused) return;
    _paused = false;
    final current = state;
    if (current is! QrPanelShowing) return;
    final left = _timeLeft();
    if (left <= Duration.zero) return _replace(current.code, emit);
    if (await _claimIfConsumed(current.code.id, emit)) return;
    if (isClosed || _paused || state != current) return;
    emit(QrPanelShowing(code: current.code, refreshIn: _timeLeft()));
    _startTimers();
  }

  Future<void> _onPollDue(
    _QrPanelPollDue event,
    Emitter<QrPanelState> emit,
  ) async {
    final current = state;
    if (current is! QrPanelShowing) return;
    await _claimIfConsumed(current.code.id, emit);
  }

  Future<bool> _claimIfConsumed(
    String codeId,
    Emitter<QrPanelState> emit,
  ) async {
    final result = await _check(codeId);
    final status = result.dataOrNull;
    final profileId = status?.profileId;
    if (isClosed || status == null || !status.consumed || profileId == null) {
      return false;
    }
    if (state is QrPanelClaimed) return true;
    _stopTimers();
    emit(QrPanelClaimed(profileId));
    return true;
  }

  void _startTimers() {
    _stopTimers();
    _ticker = Timer.periodic(tick, (_) => add(const _QrPanelTicked()));
    _poller = Timer.periodic(pollEvery, (_) => add(const _QrPanelPollDue()));
  }

  void _stopTimers() {
    _ticker?.cancel();
    _poller?.cancel();
    _ticker = null;
    _poller = null;
  }

  @override
  Future<void> close() {
    _stopTimers();
    return super.close();
  }
}
