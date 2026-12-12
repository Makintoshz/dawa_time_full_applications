import '../../../../core/error/exceptions.dart';
import '../../domain/entities/device_role.dart';
import '../../domain/entities/device_session.dart';

final class RegistrationModel {
  const RegistrationModel({
    required this.deviceId,
    required this.role,
    required this.token,
  });

  factory RegistrationModel.fromJson(Object? json) {
    if (json is Map && json['device'] is Map) {
      final device = json['device'] as Map;
      final id = device['id'];
      final role = DeviceRole.fromWireName(device['role'] as String?);
      final token = json['token'];
      if (id is String &&
          id.isNotEmpty &&
          role != null &&
          token is String &&
          token.isNotEmpty) {
        return RegistrationModel(deviceId: id, role: role, token: token);
      }
    }
    throw const ParsingException('unexpected registration response');
  }

  final String deviceId;
  final DeviceRole role;
  final String token;

  DeviceSession toEntity() => DeviceSession(deviceId: deviceId, role: role);
}

final class DeviceInfoModel {
  const DeviceInfoModel({
    required this.platform,
    required this.locale,
    this.timezone,
  });

  final String platform;
  final String locale;
  final String? timezone;
}
