import 'dart:typed_data';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/connectivity_source.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/calendar_date.dart';
import '../../domain/entities/food_relation.dart';
import '../../domain/entities/medicine.dart';
import '../../domain/entities/medicine_draft.dart';
import '../../domain/usecases/delete_medicine.dart';
import '../../domain/usecases/save_medicine.dart';
import '../../domain/usecases/set_medicine_paused.dart';
import '../../domain/usecases/upload_medicine_photo.dart';

sealed class MedicineFormEvent extends Equatable {
  const MedicineFormEvent();

  @override
  List<Object?> get props => const [];
}

final class MedicineNameChanged extends MedicineFormEvent {
  const MedicineNameChanged(this.value);

  final String value;

  @override
  List<Object?> get props => [value];
}

final class MedicineDoseChanged extends MedicineFormEvent {
  const MedicineDoseChanged(this.value);

  final String value;

  @override
  List<Object?> get props => [value];
}

final class MedicineFoodRelationChanged extends MedicineFormEvent {
  const MedicineFoodRelationChanged(this.value);

  final FoodRelation value;

  @override
  List<Object?> get props => [value];
}

final class MedicineStartDateChanged extends MedicineFormEvent {
  const MedicineStartDateChanged(this.value);

  final CalendarDate value;

  @override
  List<Object?> get props => [value];
}

final class MedicineEndDateChanged extends MedicineFormEvent {
  const MedicineEndDateChanged(this.value);

  final CalendarDate? value;

  @override
  List<Object?> get props => [value];
}

final class MedicineTimeAdded extends MedicineFormEvent {
  const MedicineTimeAdded(this.time);

  final String time;

  @override
  List<Object?> get props => [time];
}

final class MedicineTimeRemoved extends MedicineFormEvent {
  const MedicineTimeRemoved(this.index);

  final int index;

  @override
  List<Object?> get props => [index];
}

final class MedicineFormSubmitted extends MedicineFormEvent {
  const MedicineFormSubmitted();
}

final class MedicinePhotoPicked extends MedicineFormEvent {
  const MedicinePhotoPicked(this.jpeg);

  final Uint8List jpeg;

  @override
  List<Object?> get props => [jpeg];
}

final class MedicinePhotoUploadRetried extends MedicineFormEvent {
  const MedicinePhotoUploadRetried();
}

final class MedicinePauseToggled extends MedicineFormEvent {
  const MedicinePauseToggled();
}

final class MedicineDeleteConfirmed extends MedicineFormEvent {
  const MedicineDeleteConfirmed();
}

enum MedicineFormStatus { editing, saving, failed, saved, deleted, linkLost }

final class MedicineFormState extends Equatable {
  const MedicineFormState({
    required this.draft,
    this.status = MedicineFormStatus.editing,
    this.errors = const {},
    this.showErrors = false,
    this.saved,
    this.initial,
    this.pendingPhoto,
    this.photoUploadFailed = false,
    this.offlineBlocked = false,
    this.actionFailed = false,
  });

  final MedicineDraft draft;
  final MedicineFormStatus status;

  final Map<MedicineField, MedicineFieldError> errors;
  final bool showErrors;

  final Medicine? saved;

  final Medicine? initial;

  final Uint8List? pendingPhoto;

  final bool photoUploadFailed;

  final bool offlineBlocked;

  final bool actionFailed;

  bool get isTerminal =>
      status == MedicineFormStatus.saved ||
      status == MedicineFormStatus.deleted ||
      status == MedicineFormStatus.linkLost;

  Medicine? get medicine => saved ?? initial;

  MedicineFieldError? errorFor(MedicineField field) =>
      showErrors ? errors[field] : null;

  MedicineFormState copyWith({
    MedicineDraft? draft,
    MedicineFormStatus? status,
    Map<MedicineField, MedicineFieldError>? errors,
    bool? showErrors,
    Medicine? saved,
    Uint8List? pendingPhoto,
    bool clearPendingPhoto = false,
    bool? photoUploadFailed,
    bool? offlineBlocked,
    bool? actionFailed,
  }) => MedicineFormState(
    draft: draft ?? this.draft,
    status: status ?? this.status,
    errors: errors ?? this.errors,
    showErrors: showErrors ?? this.showErrors,
    saved: saved ?? this.saved,
    initial: initial,
    pendingPhoto: clearPendingPhoto ? null : pendingPhoto ?? this.pendingPhoto,
    photoUploadFailed: photoUploadFailed ?? this.photoUploadFailed,
    offlineBlocked: offlineBlocked ?? this.offlineBlocked,
    actionFailed: actionFailed ?? this.actionFailed,
  );

  @override
  List<Object?> get props => [
    draft,
    status,
    errors,
    showErrors,
    saved,
    initial,
    pendingPhoto,
    photoUploadFailed,
    offlineBlocked,
    actionFailed,
  ];
}

class MedicineFormBloc extends Bloc<MedicineFormEvent, MedicineFormState> {
  MedicineFormBloc({
    required this._save,
    required this._uploadPhoto,
    required this._setPaused,
    required this._delete,
    required this._connectivity,
    required String profileId,
    required CalendarDate today,
    Medicine? initial,
  }) : super(
         MedicineFormState(
           draft: initial == null
               ? MedicineDraft.empty(profileId: profileId, today: today)
               : MedicineDraft.fromMedicine(initial),
           initial: initial,
         ),
       ) {
    on<MedicineFormEvent>(_onEvent, transformer: sequential());
  }

  final SaveMedicine _save;
  final UploadMedicinePhoto _uploadPhoto;
  final SetMedicinePaused _setPaused;
  final DeleteMedicine _delete;
  final ConnectivitySource _connectivity;

  Future<void> _onEvent(
    MedicineFormEvent event,
    Emitter<MedicineFormState> emit,
  ) async {
    if (state.isTerminal) return;
    if ((state.offlineBlocked || state.actionFailed) &&
        state.status != MedicineFormStatus.saving) {
      emit(state.copyWith(offlineBlocked: false, actionFailed: false));
    }
    final draft = state.draft;
    final next = switch (event) {
      MedicineNameChanged(:final value) => draft.copyWith(name: value),
      MedicineDoseChanged(:final value) => draft.copyWith(dose: value),
      MedicineFoodRelationChanged(:final value) => draft.copyWith(
        foodRelation: value,
      ),
      MedicineStartDateChanged(:final value) => draft.copyWith(
        startDate: value,
      ),
      MedicineEndDateChanged(:final value) => draft.copyWith(
        endDate: () => value,
      ),
      MedicineTimeAdded(:final time) => draft.copyWith(
        doseTimes: List.unmodifiable([...draft.doseTimes, time]),
      ),
      MedicineTimeRemoved(:final index)
          when index >= 0 && index < draft.doseTimes.length =>
        draft.copyWith(
          doseTimes: List.unmodifiable([...draft.doseTimes]..removeAt(index)),
        ),
      MedicineTimeRemoved() => draft,
      MedicineFormSubmitted() ||
      MedicinePhotoPicked() ||
      MedicinePhotoUploadRetried() ||
      MedicinePauseToggled() ||
      MedicineDeleteConfirmed() => null,
    };

    if (next != null) {
      final status = state.status == MedicineFormStatus.failed
          ? MedicineFormStatus.editing
          : state.status;
      emit(
        state.copyWith(
          draft: next,
          errors: validateMedicineDraft(next),
          status: status,
        ),
      );
      return;
    }

    if (state.status == MedicineFormStatus.saving) return;
    switch (event) {
      case MedicinePhotoPicked(:final jpeg):
        final status = state.status == MedicineFormStatus.failed
            ? MedicineFormStatus.editing
            : state.status;
        emit(state.copyWith(pendingPhoto: jpeg, status: status));
        return;
      case MedicinePhotoUploadRetried():
        final saved = state.saved;
        if (saved != null &&
            state.pendingPhoto != null &&
            await _online(emit)) {
          await _upload(saved, emit);
        }
        return;
      case MedicinePauseToggled():
        final medicine = state.medicine;
        if (medicine != null && await _online(emit)) {
          await _togglePaused(medicine, emit);
        }
        return;
      case MedicineDeleteConfirmed():
        final medicine = state.medicine;
        if (medicine != null && await _online(emit)) {
          await _deleteMedicine(medicine, emit);
        }
        return;
      default:
        break;
    }

    final errors = validateMedicineDraft(draft);
    if (errors.isNotEmpty) {
      emit(
        state.copyWith(
          errors: errors,
          showErrors: true,
          status: MedicineFormStatus.editing,
        ),
      );
      return;
    }
    if (!await _online(emit)) return;

    emit(
      state.copyWith(
        errors: errors,
        showErrors: true,
        status: MedicineFormStatus.saving,
      ),
    );
    final result = await _save(_normalized(draft));
    switch (result) {
      case Ok(:final value) when state.pendingPhoto == null:
        emit(state.copyWith(status: MedicineFormStatus.saved, saved: value));
      case Ok(:final value):
        await _upload(value, emit);
      case Err(failure: NotFoundFailure()):
        emit(state.copyWith(status: MedicineFormStatus.linkLost));
      case Err():
        emit(state.copyWith(status: MedicineFormStatus.failed));
    }
  }

  Future<bool> _online(Emitter<MedicineFormState> emit) async {
    if (await _connectivity.isOnline()) return true;
    emit(
      state.copyWith(offlineBlocked: true, status: MedicineFormStatus.editing),
    );
    return false;
  }

  Future<void> _togglePaused(
    Medicine medicine,
    Emitter<MedicineFormState> emit,
  ) async {
    emit(state.copyWith(status: MedicineFormStatus.saving));
    final result = await _setPaused((
      medicineId: medicine.id,
      paused: !medicine.paused,
    ));
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(status: MedicineFormStatus.saved, saved: value));
      case Err(failure: NotFoundFailure()):
        emit(state.copyWith(status: MedicineFormStatus.linkLost));
      case Err():
        emit(
          state.copyWith(
            status: MedicineFormStatus.editing,
            actionFailed: true,
          ),
        );
    }
  }

  Future<void> _deleteMedicine(
    Medicine medicine,
    Emitter<MedicineFormState> emit,
  ) async {
    emit(state.copyWith(status: MedicineFormStatus.saving));
    final result = await _delete(medicine.id);
    switch (result) {
      case Ok():
        emit(state.copyWith(status: MedicineFormStatus.deleted));
      case Err(failure: NotFoundFailure()):
        emit(state.copyWith(status: MedicineFormStatus.linkLost));
      case Err():
        emit(
          state.copyWith(
            status: MedicineFormStatus.editing,
            actionFailed: true,
          ),
        );
    }
  }

  Future<void> _upload(
    Medicine medicine,
    Emitter<MedicineFormState> emit,
  ) async {
    emit(
      state.copyWith(
        status: MedicineFormStatus.saving,
        saved: medicine,
        photoUploadFailed: false,
      ),
    );
    final result = await _uploadPhoto((
      medicineId: medicine.id,
      jpeg: state.pendingPhoto!,
    ));
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(status: MedicineFormStatus.saved, saved: value));
      case Err(failure: NotFoundFailure()):
        emit(
          state.copyWith(status: MedicineFormStatus.linkLost, saved: medicine),
        );
      case Err():
        emit(
          state.copyWith(
            status: MedicineFormStatus.editing,
            saved: medicine,
            draft: MedicineDraft.fromMedicine(medicine),
            photoUploadFailed: true,
          ),
        );
    }
  }

  static MedicineDraft _normalized(MedicineDraft draft) => draft.copyWith(
    doseTimes: List.unmodifiable([...draft.doseTimes]..sort()),
  );
}
