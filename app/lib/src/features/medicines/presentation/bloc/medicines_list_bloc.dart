import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/medicine.dart';
import '../../domain/usecases/get_medicines.dart';

sealed class MedicinesListEvent extends Equatable {
  const MedicinesListEvent();

  @override
  List<Object?> get props => const [];
}

final class MedicinesListRequested extends MedicinesListEvent {
  const MedicinesListRequested();
}

final class MedicinesListRefreshed extends MedicinesListEvent {
  const MedicinesListRefreshed({this.done});

  final Completer<void>? done;
}

sealed class MedicinesListState extends Equatable {
  const MedicinesListState();

  @override
  List<Object?> get props => const [];
}

final class MedicinesListLoading extends MedicinesListState {
  const MedicinesListLoading();
}

final class MedicinesListLoaded extends MedicinesListState {
  const MedicinesListLoaded(this.medicines);

  final List<Medicine> medicines;

  @override
  List<Object?> get props => [medicines];
}

final class MedicinesListFailed extends MedicinesListState {
  const MedicinesListFailed();
}

final class MedicinesListLinkLost extends MedicinesListState {
  const MedicinesListLinkLost();
}

class MedicinesListBloc extends Bloc<MedicinesListEvent, MedicinesListState> {
  MedicinesListBloc({required this._getMedicines, required this.profileId})
    : super(const MedicinesListLoading()) {
    on<MedicinesListEvent>(_onLoad, transformer: restartable());
  }

  final GetMedicines _getMedicines;
  final String profileId;

  Future<void> _onLoad(
    MedicinesListEvent event,
    Emitter<MedicinesListState> emit,
  ) async {
    final done = switch (event) {
      MedicinesListRefreshed(:final done) => done,
      MedicinesListRequested() => null,
    };
    try {
      final showSkeleton =
          event is MedicinesListRequested || state is! MedicinesListLoaded;
      if (showSkeleton && state is! MedicinesListLoading) {
        emit(const MedicinesListLoading());
      }
      final result = await _getMedicines(profileId);
      if (emit.isDone) return;
      switch (result) {
        case Ok(:final value):
          emit(MedicinesListLoaded(value));
        case Err(failure: NotFoundFailure()):
          emit(const MedicinesListLinkLost());
        case Err():
          if (state is! MedicinesListLoaded) emit(const MedicinesListFailed());
      }
    } finally {
      if (done != null && !done.isCompleted) done.complete();
    }
  }
}
