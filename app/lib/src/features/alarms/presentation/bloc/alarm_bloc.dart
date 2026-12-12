import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/alarm/haptics.dart';
import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/entities/alarm_slot.dart';
import '../../domain/usecases/confirm_slot.dart';
import '../../domain/usecases/send_pending_confirmations.dart';
import '../../domain/usecases/stop_ring.dart';

sealed class AlarmEvent extends Equatable {
  const AlarmEvent();

  @override
  List<Object?> get props => const [];
}

final class AlarmStarted extends AlarmEvent {
  const AlarmStarted();
}

final class AlarmConfirmed extends AlarmEvent {
  const AlarmConfirmed();
}

final class AlarmSnoozed extends AlarmEvent {
  const AlarmSnoozed();
}

final class _AlarmTimedOut extends AlarmEvent {
  const _AlarmTimedOut();
}

final class _AlarmDoneElapsed extends AlarmEvent {
  const _AlarmDoneElapsed();
}

enum AlarmStatus { ringing, quiet, done, closed }

final class AlarmScreenState extends Equatable {
  const AlarmScreenState(this.status);

  final AlarmStatus status;

  @override
  List<Object?> get props => [status];
}

class AlarmBloc extends Bloc<AlarmEvent, AlarmScreenState> {
  AlarmBloc({
    required this.slot,
    required this._confirm,
    required this._stopRing,
    required this._haptics,
    required this._sendOutbox,
    DateTime Function()? clock,
    this.ringTimeout = const Duration(minutes: 5),
    this.doneDuration = const Duration(seconds: 2),
  }) : _clock = clock ?? DateTime.now,
       super(
         AlarmScreenState(
           slot.isSilent ? AlarmStatus.quiet : AlarmStatus.ringing,
         ),
       ) {
    on<AlarmEvent>(_onEvent, transformer: sequential());
  }

  final AlarmSlot slot;
  final ConfirmSlot _confirm;
  final StopRing _stopRing;
  final Haptics _haptics;
  final SendPendingConfirmations _sendOutbox;
  final DateTime Function() _clock;
  final Duration ringTimeout;
  final Duration doneDuration;
  Timer? _timeout;
  Timer? _closeTimer;

  bool get _acting =>
      state.status == AlarmStatus.ringing || state.status == AlarmStatus.quiet;

  Future<void> _onEvent(
    AlarmEvent event,
    Emitter<AlarmScreenState> emit,
  ) async {
    switch (event) {
      case AlarmStarted():
        if (slot.isSilent) return;
        _timeout?.cancel();
        _timeout = Timer(ringTimeout, () => add(const _AlarmTimedOut()));
      case _AlarmTimedOut():
        if (state.status != AlarmStatus.ringing) return;
        await _stop();
        emit(const AlarmScreenState(AlarmStatus.quiet));
      case AlarmConfirmed():
        if (!_acting) return;
        _timeout?.cancel();
        final takenAt = _clock();
        final result = await _confirm((slot: slot, takenAt: takenAt));
        if (result case Err(:final failure)) {
          AppLogger.warning('confirm failed: ${slot.platformId}', failure);
        }
        _sendInBackground();
        try {
          await _haptics.success();
        } catch (_) {}
        emit(const AlarmScreenState(AlarmStatus.done));
        _closeTimer = Timer(doneDuration, () => add(const _AlarmDoneElapsed()));
      case AlarmSnoozed():
        if (!_acting) return;
        _timeout?.cancel();
        if (!slot.isSilent) await _stop();
        emit(const AlarmScreenState(AlarmStatus.closed));
      case _AlarmDoneElapsed():
        if (state.status == AlarmStatus.done) {
          emit(const AlarmScreenState(AlarmStatus.closed));
        }
    }
  }

  void _sendInBackground() {
    try {
      unawaited(
        _sendOutbox(const NoParams()).then(
          (result) {
            if (result case Err(:final failure)) {
              AppLogger.warning('outbox send after confirm failed', failure);
            }
          },
          onError: (Object e) =>
              AppLogger.warning('outbox send after confirm failed', e),
        ),
      );
    } catch (e) {
      AppLogger.warning('outbox send after confirm failed', e);
    }
  }

  Future<void> _stop() async {
    final result = await _stopRing(slot.platformId);
    if (result case Err(:final failure)) {
      AppLogger.warning('ring stop failed: ${slot.platformId}', failure);
    }
  }

  @override
  Future<void> close() {
    _timeout?.cancel();
    _closeTimer?.cancel();
    return super.close();
  }
}
