import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../../../alarms/domain/entities/parent_doses.dart';
import '../../../alarms/domain/usecases/get_parent_doses.dart';
import '../../../alarms/domain/usecases/watch_confirmations.dart';

sealed class ParentDosesEvent extends Equatable {
  const ParentDosesEvent();

  @override
  List<Object?> get props => const [];
}

final class ParentDosesStarted extends ParentDosesEvent {
  const ParentDosesStarted();
}

final class ParentDosesRefreshed extends ParentDosesEvent {
  const ParentDosesRefreshed();
}

final class _ConfirmationsChanged extends ParentDosesEvent {
  const _ConfirmationsChanged();
}

final class _BoundaryReached extends ParentDosesEvent {
  const _BoundaryReached();
}

sealed class ParentDosesState extends Equatable {
  const ParentDosesState();

  @override
  List<Object?> get props => const [];
}

final class ParentDosesLoading extends ParentDosesState {
  const ParentDosesLoading();
}

final class ParentDosesLoaded extends ParentDosesState {
  const ParentDosesLoaded(this.doses);

  final ParentDoses doses;

  @override
  List<Object?> get props => [doses];
}

class ParentDosesBloc extends Bloc<ParentDosesEvent, ParentDosesState> {
  ParentDosesBloc({
    required this._getDoses,
    required this._watchConfirmations,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const ParentDosesLoading()) {
    on<ParentDosesEvent>(_onEvent, transformer: sequential());
  }

  static const Duration retryAfter = Duration(seconds: 30);

  final GetParentDoses _getDoses;
  final WatchConfirmations _watchConfirmations;
  final DateTime Function() _clock;
  StreamSubscription<void>? _subscription;
  Timer? _boundary;

  Future<void> _onEvent(
    ParentDosesEvent event,
    Emitter<ParentDosesState> emit,
  ) async {
    if (event is ParentDosesStarted && _subscription == null) {
      _subscription = _watchConfirmations().listen(
        (_) => add(const _ConfirmationsChanged()),
        onError: (Object e) =>
            AppLogger.warning('confirmation stream failed', e),
      );
    }
    final result = await _getDoses(const NoParams());
    switch (result) {
      case Ok(value: final data):
        emit(ParentDosesLoaded(data));
        _arm(data.refreshAt);
      case Err(:final failure):
        AppLogger.warning('parent home load failed', failure);
        if (state is ParentDosesLoading) {
          emit(const ParentDosesLoaded(ParentDoses.empty));
        }
        _arm(_clock().add(retryAfter));
    }
  }

  void _arm(DateTime? at) {
    _boundary?.cancel();
    _boundary = null;
    if (at == null || isClosed) return;
    var wait = at.difference(_clock());
    if (wait.isNegative) wait = Duration.zero;
    _boundary = Timer(wait, () {
      if (!isClosed) add(const _BoundaryReached());
    });
  }

  @override
  Future<void> close() async {
    _boundary?.cancel();
    await _subscription?.cancel();
    return super.close();
  }
}
