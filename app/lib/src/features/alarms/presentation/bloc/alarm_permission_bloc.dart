import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/alarm/alarm_permission.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/usecases/check_alarm_permissions.dart';
import '../../domain/usecases/request_alarm_permission.dart';

sealed class AlarmPermissionEvent extends Equatable {
  const AlarmPermissionEvent();

  @override
  List<Object?> get props => const [];
}

final class AlarmPermissionsChecked extends AlarmPermissionEvent {
  const AlarmPermissionsChecked();
}

final class AlarmPermissionRequested extends AlarmPermissionEvent {
  const AlarmPermissionRequested(this.permission);

  final AlarmPermission permission;

  @override
  List<Object?> get props => [permission];
}

sealed class AlarmPermissionState extends Equatable {
  const AlarmPermissionState();

  @override
  List<Object?> get props => const [];
}

final class AlarmPermissionChecking extends AlarmPermissionState {
  const AlarmPermissionChecking();
}

final class AlarmPermissionMissing extends AlarmPermissionState {
  const AlarmPermissionMissing(this.missing);

  final List<AlarmPermission> missing;

  @override
  List<Object?> get props => [missing];
}

final class AlarmPermissionGranted extends AlarmPermissionState {
  const AlarmPermissionGranted();
}

class AlarmPermissionBloc
    extends Bloc<AlarmPermissionEvent, AlarmPermissionState> {
  AlarmPermissionBloc({required this._check, required this._request})
    : super(const AlarmPermissionChecking()) {
    on<AlarmPermissionEvent>(_onEvent, transformer: sequential());
  }

  final CheckAlarmPermissions _check;
  final RequestAlarmPermission _request;

  Future<void> _onEvent(
    AlarmPermissionEvent event,
    Emitter<AlarmPermissionState> emit,
  ) async {
    if (event case AlarmPermissionRequested(:final permission)) {
      await _request(permission);
    }
    final missing =
        (await _check(const NoParams())).dataOrNull ??
        const <AlarmPermission>[];
    emit(
      missing.isEmpty
          ? const AlarmPermissionGranted()
          : AlarmPermissionMissing(List.unmodifiable(missing)),
    );
  }
}
