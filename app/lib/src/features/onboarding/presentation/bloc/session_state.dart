import 'package:equatable/equatable.dart';

import '../../domain/entities/device_role.dart';

sealed class SessionState extends Equatable {
  const SessionState();

  DeviceRole? get role => null;

  @override
  List<Object?> get props => const [];
}

final class SessionUnregistered extends SessionState {
  const SessionUnregistered();
}

final class SessionActive extends SessionState {
  const SessionActive(this._role);

  final DeviceRole _role;

  @override
  DeviceRole get role => _role;

  @override
  List<Object?> get props => [_role];
}
