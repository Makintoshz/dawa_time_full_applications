import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/lifecycle/deletion_guard.dart';
import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../sync/domain/entities/profile_deleted_signal.dart';
import '../../../sync/domain/usecases/forget_deleted_profile.dart';
import '../../domain/usecases/get_parent_pairing_state.dart';
import '../../domain/usecases/recover_replaced_parent_device.dart';
import '../../domain/usecases/verify_parent_pairing.dart';

sealed class ParentStatusEvent extends Equatable {
  const ParentStatusEvent();

  @override
  List<Object?> get props => const [];
}

final class ParentStatusRequested extends ParentStatusEvent {
  const ParentStatusRequested();
}

final class ParentStatusResumed extends ParentStatusEvent {
  const ParentStatusResumed();
}

final class ParentStatusPaused extends ParentStatusEvent {
  const ParentStatusPaused();
}

final class ParentPaired extends ParentStatusEvent {
  const ParentPaired(this.profileId);

  final String profileId;

  @override
  List<Object?> get props => [profileId];
}

final class ParentStatusRevoked extends ParentStatusEvent {
  const ParentStatusRevoked();
}

final class ParentProfileDeletedRemotely extends ParentStatusEvent {
  const ParentProfileDeletedRemotely([this.profileId]);

  final String? profileId;

  @override
  List<Object?> get props => [profileId];
}

final class _ParentStatusVerifyDue extends ParentStatusEvent {
  const _ParentStatusVerifyDue();
}

sealed class ParentStatusState extends Equatable {
  const ParentStatusState();

  @override
  List<Object?> get props => const [];
}

final class ParentStatusLoading extends ParentStatusState {
  const ParentStatusLoading();
}

final class ParentStatusUnpaired extends ParentStatusState {
  const ParentStatusUnpaired({this.replaced = false, this.deleted = false});

  final bool replaced;
  final bool deleted;

  @override
  List<Object?> get props => [replaced, deleted];
}

final class ParentStatusPaired extends ParentStatusState {
  const ParentStatusPaired(this.profileId);

  final String profileId;

  @override
  List<Object?> get props => [profileId];
}

class ParentStatusBloc extends Bloc<ParentStatusEvent, ParentStatusState> {
  ParentStatusBloc({
    required this._getState,
    required this._verify,
    required this._recover,
    required this._forgetDeleted,
    this._deleting,
    Stream<ProfileDeletedSignal>? profileDeleted,
    this.pollInterval = defaultPollInterval,
  }) : super(const ParentStatusLoading()) {
    on<ParentStatusRequested>(_onRequested);
    on<ParentPaired>(_onPaired);
    on<ParentStatusResumed>(_onResumed);
    on<ParentStatusPaused>(_onPaused);
    on<ParentStatusRevoked>(_onRevoked, transformer: droppable());
    on<_ParentStatusVerifyDue>(_onVerifyDue, transformer: droppable());
    on<ParentProfileDeletedRemotely>(
      _onDeletedRemotely,
      transformer: droppable(),
    );
    _deletions = profileDeleted?.listen(
      (signal) => add(ParentProfileDeletedRemotely(signal.profileId)),
      onError: (Object _) {},
    );
  }

  static const Duration defaultPollInterval = Duration(seconds: 60);

  final GetParentPairingState _getState;
  final VerifyParentPairing _verify;
  final RecoverReplacedParentDevice _recover;
  final ForgetDeletedProfile _forgetDeleted;
  final DeletionGuard? _deleting;
  final Duration pollInterval;
  StreamSubscription<ProfileDeletedSignal>? _deletions;

  Timer? _timer;
  bool _paused = false;

  Future<void> _onRequested(
    ParentStatusRequested event,
    Emitter<ParentStatusState> emit,
  ) async {
    emit(const ParentStatusLoading());
    final result = await _getState(const NoParams());
    if (result case Err(failure: AuthFailure())) {
      _stopPoll();
      final recovered = await _recover(const NoParams());
      emit(ParentStatusUnpaired(replaced: recovered.isSuccess));
      return;
    }
    final profileId = result.dataOrNull;
    if (profileId == null) {
      _stopPoll();
      emit(const ParentStatusUnpaired());
      return;
    }
    emit(ParentStatusPaired(profileId));
    _startPoll();
    add(const _ParentStatusVerifyDue());
  }

  void _onPaired(ParentPaired event, Emitter<ParentStatusState> emit) {
    emit(ParentStatusPaired(event.profileId));
    _startPoll();
  }

  void _onResumed(ParentStatusResumed event, Emitter<ParentStatusState> emit) {
    _paused = false;
    if (state is! ParentStatusPaired) return;
    _startPoll();
    add(const _ParentStatusVerifyDue());
  }

  void _onPaused(ParentStatusPaused event, Emitter<ParentStatusState> emit) {
    _paused = true;
    _stopPoll();
  }

  Future<void> _onRevoked(
    ParentStatusRevoked event,
    Emitter<ParentStatusState> emit,
  ) async {
    if (state is! ParentStatusUnpaired) return;
    final recovered = await _recover(const NoParams());
    if (recovered.isSuccess && state is ParentStatusUnpaired) {
      emit(const ParentStatusUnpaired(replaced: true));
    }
  }

  Future<void> _onVerifyDue(
    _ParentStatusVerifyDue event,
    Emitter<ParentStatusState> emit,
  ) async {
    if (state is! ParentStatusPaired) return;
    if (_deleting?.isActive ?? false) return;
    final result = await _verify(const NoParams());
    if (state is! ParentStatusPaired) return;
    switch (result) {
      case Ok(value: final String id):
        emit(ParentStatusPaired(id));
      case Ok():
        await _onDeleted(emit);
      case Err(failure: AuthFailure()):
        final recovered = await _recover(const NoParams());
        if (recovered.isSuccess && state is ParentStatusPaired) {
          _stopPoll();
          emit(const ParentStatusUnpaired(replaced: true));
        }
      case Err():
        break;
    }
  }

  Future<void> _onDeletedRemotely(
    ParentProfileDeletedRemotely event,
    Emitter<ParentStatusState> emit,
  ) async {
    final current = state;
    if (current is! ParentStatusPaired) return;
    final profileId = event.profileId;
    if (profileId != null && profileId != current.profileId) return;
    await _onDeleted(emit);
  }

  Future<void> _onDeleted(Emitter<ParentStatusState> emit) async {
    _stopPoll();
    await _forgetDeleted(const NoParams());
    if (state is ParentStatusPaired) {
      emit(const ParentStatusUnpaired(deleted: true));
    }
  }

  void _startPoll() {
    _timer?.cancel();
    if (_paused) return;
    _timer = Timer.periodic(pollInterval, (_) {
      if (!isClosed) add(const _ParentStatusVerifyDue());
    });
  }

  void _stopPoll() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<void> close() async {
    _stopPoll();
    await _deletions?.cancel();
    return super.close();
  }
}
