import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../escalation/domain/entities/dose_missed_signal.dart';
import '../../../pairing/domain/entities/parent_profile_summary.dart';
import '../../../sync/domain/entities/profile_deleted_signal.dart';
import '../../domain/usecases/get_linked_parents.dart';
import '../../domain/usecases/unlink_parent.dart';

sealed class ParentsListEvent extends Equatable {
  const ParentsListEvent();

  @override
  List<Object?> get props => const [];
}

sealed class ParentsListLoadEvent extends ParentsListEvent {
  const ParentsListLoadEvent();
}

final class ParentsListRequested extends ParentsListLoadEvent {
  const ParentsListRequested();
}

final class ParentsListRefreshed extends ParentsListLoadEvent {
  const ParentsListRefreshed({this.done});

  final Completer<void>? done;
}

final class ParentUnlinkRequested extends ParentsListEvent {
  const ParentUnlinkRequested(this.parentProfileId);

  final String parentProfileId;

  @override
  List<Object?> get props => [parentProfileId];
}

sealed class ParentsListState extends Equatable {
  const ParentsListState();

  @override
  List<Object?> get props => const [];
}

final class ParentsListLoading extends ParentsListState {
  const ParentsListLoading();
}

final class ParentsListLoaded extends ParentsListState {
  const ParentsListLoaded(this.parents, {this.unlinkFailed = false});

  final List<ParentProfileSummary> parents;

  final bool unlinkFailed;

  @override
  List<Object?> get props => [parents, unlinkFailed];
}

final class ParentsListFailed extends ParentsListState {
  const ParentsListFailed();
}

class ParentsListBloc extends Bloc<ParentsListEvent, ParentsListState> {
  ParentsListBloc({
    required this._getLinkedParents,
    required this._unlinkParent,
    Stream<DoseMissedSignal>? doseMissed,
    Stream<ProfileDeletedSignal>? profileDeleted,
  }) : super(const ParentsListLoading()) {
    on<ParentsListLoadEvent>(_onLoad, transformer: restartable());
    on<ParentUnlinkRequested>(_onUnlink, transformer: sequential());
    _signals = doseMissed?.listen((_) => add(const ParentsListRefreshed()));
    _deletions = profileDeleted?.listen(
      (_) => add(const ParentsListRefreshed()),
    );
  }

  final GetLinkedParents _getLinkedParents;
  final UnlinkParent _unlinkParent;
  StreamSubscription<DoseMissedSignal>? _signals;
  StreamSubscription<ProfileDeletedSignal>? _deletions;

  int _loadSeq = 0;

  final Map<String, int> _removedAt = {};

  bool _unlinkFailedPending = false;

  Future<void> _onUnlink(
    ParentUnlinkRequested event,
    Emitter<ParentsListState> emit,
  ) async {
    if (state is! ParentsListLoaded) return;
    final result = await _unlinkParent(event.parentProfileId);
    final removed = result is Ok || result.failureOrNull is NotFoundFailure;
    if (removed) _removedAt[event.parentProfileId] = _loadSeq;
    final current = state;
    if (current is! ParentsListLoaded) {
      if (!removed) _unlinkFailedPending = true;
      return;
    }
    final parents = current.parents;
    if (removed) {
      emit(
        ParentsListLoaded(
          List.unmodifiable(
            parents.where((p) => p.id != event.parentProfileId),
          ),
        ),
      );
    } else {
      emit(ParentsListLoaded(parents));
      emit(ParentsListLoaded(parents, unlinkFailed: true));
    }
  }

  Future<void> _onLoad(
    ParentsListLoadEvent event,
    Emitter<ParentsListState> emit,
  ) async {
    final seq = ++_loadSeq;
    if (event is ParentsListRequested || state is! ParentsListLoaded) {
      emit(const ParentsListLoading());
    }
    try {
      final result = await _getLinkedParents(const NoParams());
      result.fold(
        (parents) {
          final shown = List<ParentProfileSummary>.unmodifiable(
            parents.where((p) => seq > (_removedAt[p.id] ?? 0)),
          );
          final failed = _unlinkFailedPending;
          _unlinkFailedPending = false;
          emit(ParentsListLoaded(shown));
          if (failed) emit(ParentsListLoaded(shown, unlinkFailed: true));
        },
        (_) {
          if (state is! ParentsListLoaded) emit(const ParentsListFailed());
        },
      );
    } finally {
      if (event case ParentsListRefreshed(:final done?)
          when !done.isCompleted) {
        done.complete();
      }
    }
  }

  @override
  Future<void> close() async {
    await _signals?.cancel();
    await _deletions?.cancel();
    return super.close();
  }
}
