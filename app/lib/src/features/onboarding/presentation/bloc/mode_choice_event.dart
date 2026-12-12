import 'package:equatable/equatable.dart';

import '../../domain/entities/device_role.dart';

sealed class ModeChoiceEvent extends Equatable {
  const ModeChoiceEvent();

  @override
  List<Object?> get props => const [];
}

final class ModeChosen extends ModeChoiceEvent {
  const ModeChosen(this.role);

  final DeviceRole role;

  @override
  List<Object?> get props => [role];
}

final class ModeChoiceRetried extends ModeChoiceEvent {
  const ModeChoiceRetried();
}
