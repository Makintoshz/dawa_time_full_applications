import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../../onboarding/domain/entities/device_role.dart';
import '../../domain/usecases/delete_all_data.dart';

sealed class DeleteAllEvent extends Equatable {
  const DeleteAllEvent();

  @override
  List<Object?> get props => const [];
}

final class DeleteAllConfirmed extends DeleteAllEvent {
  const DeleteAllConfirmed();
}

enum DeleteAllStatus { idle, inProgress, done, offline, failed }

final class DeleteAllState extends Equatable {
  const DeleteAllState(this.status);

  final DeleteAllStatus status;

  bool get busy =>
      status == DeleteAllStatus.inProgress || status == DeleteAllStatus.done;

  @override
  List<Object?> get props => [status];
}

class DeleteAllBloc extends Bloc<DeleteAllEvent, DeleteAllState> {
  DeleteAllBloc({required this._deleteAll, required this.role})
    : super(const DeleteAllState(DeleteAllStatus.idle)) {
    on<DeleteAllConfirmed>(_onConfirmed, transformer: droppable());
  }

  final DeleteAllData _deleteAll;
  final DeviceRole role;

  Future<void> _onConfirmed(
    DeleteAllConfirmed event,
    Emitter<DeleteAllState> emit,
  ) async {
    if (state.status == DeleteAllStatus.done) return;
    emit(const DeleteAllState(DeleteAllStatus.inProgress));
    final result = await _deleteAll(role);
    emit(switch (result) {
      Ok() => const DeleteAllState(DeleteAllStatus.done),
      Err(failure: NetworkFailure()) => const DeleteAllState(
        DeleteAllStatus.offline,
      ),
      Err() => const DeleteAllState(DeleteAllStatus.failed),
    });
  }
}
