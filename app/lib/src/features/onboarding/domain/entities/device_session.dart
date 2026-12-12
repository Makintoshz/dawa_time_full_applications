import 'package:equatable/equatable.dart';

import 'device_role.dart';

final class DeviceSession extends Equatable {
  const DeviceSession({required this.deviceId, required this.role});

  final String deviceId;
  final DeviceRole role;

  @override
  List<Object?> get props => [deviceId, role];
}
