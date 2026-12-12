import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../../domain/entities/device_role.dart';
import '../models/registration_model.dart';

abstract interface class DeviceRemoteDataSource {
  Future<RegistrationModel> register(DeviceRole role, DeviceInfoModel info);

  Future<void> updatePushToken(String pushToken);

  Future<void> deleteMe();
}

final class DeviceRemoteDataSourceImpl implements DeviceRemoteDataSource {
  const DeviceRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  static const String devicesPath = '/devices';
  static const String pushTokenPath = '/devices/me/push-token';
  static const String mePath = '/devices/me';

  @override
  Future<RegistrationModel> register(DeviceRole role, DeviceInfoModel info) =>
      guardApiCall(() async {
        final response = await _dio.post<Object?>(
          devicesPath,
          data: {
            'role': role.wireName,
            'platform': info.platform,
            'locale': info.locale,
            if (info.timezone != null) 'timezone': info.timezone,
          },
        );
        return RegistrationModel.fromJson(response.data);
      });

  @override
  Future<void> updatePushToken(String pushToken) => guardApiCall(() async {
    await _dio.put<Object?>(pushTokenPath, data: {'push_token': pushToken});
  });

  @override
  Future<void> deleteMe() => guardApiCall(() async {
    await _dio.delete<Object?>(mePath);
  });
}
