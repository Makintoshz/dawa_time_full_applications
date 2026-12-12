import 'package:equatable/equatable.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/device_role.dart';
import '../../domain/entities/device_session.dart';

sealed class ModeChoiceState extends Equatable {
  const ModeChoiceState();

  @override
  List<Object?> get props => const [];
}

final class ModeChoiceIdle extends ModeChoiceState {
  const ModeChoiceIdle();
}

final class ModeChoiceSubmitting extends ModeChoiceState {
  const ModeChoiceSubmitting(this.role);

  final DeviceRole role;

  @override
  List<Object?> get props => [role];
}

final class ModeChoiceFailed extends ModeChoiceState {
  const ModeChoiceFailed({required this.role, required this.failure});

  final DeviceRole role;
  final Failure failure;

  @override
  List<Object?> get props => [role, failure];
}

final class ModeChoiceSucceeded extends ModeChoiceState {
  const ModeChoiceSucceeded(this.session);

  final DeviceSession session;

  @override
  List<Object?> get props => [session];
}
