import 'package:equatable/equatable.dart';

import '../../domain/entities/device_role.dart';

sealed class SessionEvent extends Equatable {
  const SessionEvent();

  @override
  List<Object?> get props => const [];
}

final class SessionRegistered extends SessionEvent {
  const SessionRegistered(this.role);

  final DeviceRole role;

  @override
  List<Object?> get props => [role];
}

final class SessionCleared extends SessionEvent {
  const SessionCleared();
}
