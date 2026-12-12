import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/connectivity_source.dart';
import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../../../alarms/domain/usecases/send_pending_confirmations.dart';
import '../../../medicines/domain/entities/calendar_date.dart';
import '../../../medicines/domain/entities/medicine.dart';
import '../../domain/entities/sync_signal.dart';
import '../../domain/services/sync_signal_source.dart';
import '../../domain/usecases/get_local_snapshot.dart';
import '../../domain/usecases/handle_sync_signal.dart';
import '../../domain/usecases/schedule_background_sync.dart';
import '../../domain/usecases/sync_parent_snapshot.dart';

sealed class ParentMedicinesEvent extends Equatable {
  const ParentMedicinesEvent();

  @override
  List<Object?> get props => const [];
}

final class ParentMedicinesStarted extends ParentMedicinesEvent {
  const ParentMedicinesStarted();
}

final class ParentMedicinesResumed extends ParentMedicinesEvent {
  const ParentMedicinesResumed();
}

final class _NetworkReturned extends ParentMedicinesEvent {
  const _NetworkReturned();
}

final class _SyncSignalReceived extends ParentMedicinesEvent {
  const _SyncSignalReceived(this.signal);

  final SyncSignal signal;

  @override
  List<Object?> get props => [signal];
}

sealed class ParentMedicinesState extends Equatable {
  const ParentMedicinesState();

  @override
  List<Object?> get props => const [];
}

final class ParentMedicinesLoading extends ParentMedicinesState {
  const ParentMedicinesLoading();
}

final class ParentMedicinesLoaded extends ParentMedicinesState {
  const ParentMedicinesLoaded(this.medicines, {this.photoPaths = const {}});

  final List<Medicine> medicines;

  final Map<String, String> photoPaths;

  String? photoPathOf(Medicine medicine) {
    final photoId = medicine.photoId;
    return photoId == null ? null : photoPaths[photoId];
  }

  @override
  List<Object?> get props => [medicines, photoPaths];
}

final class ParentMedicinesGone extends ParentMedicinesState {
  const ParentMedicinesGone();
}

class ParentMedicinesBloc
    extends Bloc<ParentMedicinesEvent, ParentMedicinesState> {
  ParentMedicinesBloc({
    required this._getLocal,
    required this._sync,
    required this._handleSignal,
    required SyncSignalSource signals,
    required ConnectivitySource connectivity,
    required this._schedule,
    required this._sendOutbox,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super(const ParentMedicinesLoading()) {
    on<ParentMedicinesEvent>(_onEvent, transformer: sequential());
    _subscription = signals.signals.listen(
      (signal) => add(_SyncSignalReceived(signal)),
      onError: (Object _) {},
    );
    _network = connectivity.watch().listen(_onNetwork, onError: (Object _) {});
  }

  final GetLocalSnapshot _getLocal;
  final SyncParentSnapshot _sync;
  final HandleSyncSignal _handleSignal;
  final ScheduleBackgroundSync _schedule;
  final SendPendingConfirmations _sendOutbox;
  final DateTime Function() _now;
  late final StreamSubscription<SyncSignal> _subscription;
  late final StreamSubscription<bool> _network;
  bool? _online;
  bool _scheduled = false;

  void _onNetwork(bool online) {
    final was = _online;
    _online = online;
    if (was == false && online && !isClosed) add(const _NetworkReturned());
  }

  Future<void> _onEvent(
    ParentMedicinesEvent event,
    Emitter<ParentMedicinesState> emit,
  ) async {
    if (state is ParentMedicinesGone) return;
    final Result<Object?> result;
    switch (event) {
      case ParentMedicinesStarted():
        _scheduleOnce();
        _sendInBackground();
        await _emitLocal(emit);
        result = await _sync(const NoParams());
      case ParentMedicinesResumed() || _NetworkReturned():
        _sendInBackground();
        result = await _sync(const NoParams());
      case _SyncSignalReceived(:final signal):
        result = await _handleSignal(signal);
    }
    if (result.failureOrNull is NotFoundFailure) {
      emit(const ParentMedicinesGone());
      return;
    }
    await _emitLocal(emit);
  }

  Future<void> _emitLocal(Emitter<ParentMedicinesState> emit) async {
    final result = await _getLocal(const NoParams());
    switch (result) {
      case Ok(:final value):
        final today = CalendarDate.fromDateTime(_now());
        emit(
          ParentMedicinesLoaded(
            List.unmodifiable([
              for (final medicine in value?.medicines ?? const <Medicine>[])
                if (medicine.endDate == null ||
                    !medicine.endDate!.isBefore(today))
                  medicine,
            ]),
            photoPaths: value?.photoPaths ?? const {},
          ),
        );
      case Err():
        if (state is ParentMedicinesLoading) {
          emit(const ParentMedicinesLoaded([]));
        }
    }
  }

  void _sendInBackground() {
    try {
      unawaited(
        _sendOutbox(const NoParams()).then((result) {
          if (result case Err(:final failure)) {
            AppLogger.warning('outbox send failed', failure);
          }
        }, onError: (Object e) => AppLogger.warning('outbox send failed', e)),
      );
    } catch (e) {
      AppLogger.warning('outbox send failed', e);
    }
  }

  void _scheduleOnce() {
    if (_scheduled) return;
    _scheduled = true;
    try {
      unawaited(
        _schedule(const NoParams()).then((_) {}, onError: (Object _) {}),
      );
    } catch (_) {}
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    await _network.cancel();
    return super.close();
  }
}
