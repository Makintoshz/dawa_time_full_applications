import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/device_role.dart';
import '../../domain/usecases/register_device.dart';
import 'mode_choice_event.dart';
import 'mode_choice_state.dart';

class ModeChoiceBloc extends Bloc<ModeChoiceEvent, ModeChoiceState> {
  ModeChoiceBloc({required this._registerDevice})
    : super(const ModeChoiceIdle()) {
    on<ModeChoiceEvent>(_onEvent, transformer: droppable());
  }

  final RegisterDevice _registerDevice;

  Future<void> _onEvent(
    ModeChoiceEvent event,
    Emitter<ModeChoiceState> emit,
  ) async {
    final role = switch (event) {
      ModeChosen(:final role) => role,
      ModeChoiceRetried() => _lastRole,
    };
    if (role == null) return;
    await _register(role, emit);
  }

  DeviceRole? get _lastRole => switch (state) {
    ModeChoiceFailed(:final role) => role,
    _ => null,
  };

  Future<void> _register(DeviceRole role, Emitter<ModeChoiceState> emit) async {
    if (state is ModeChoiceSucceeded) return;
    emit(ModeChoiceSubmitting(role));
    final result = await _registerDevice(role);
    result.fold(
      (session) => emit(ModeChoiceSucceeded(session)),
      (failure) => emit(ModeChoiceFailed(role: role, failure: failure)),
    );
  }
}
