import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/alarm/alarm_permission_service_impl.dart';
import '../../../../core/utils/logger.dart';
import '../../../pairing/domain/services/app_settings_opener.dart';
import '../../domain/entities/phone_maker.dart';
import '../../domain/services/battery_settings.dart';

final class AndroidBatterySettings implements BatterySettings {
  AndroidBatterySettings({
    required this._settings,
    this._api = const PermissionApi(),
    this._channel = const MethodChannel(deviceChannelName),
  });

  static const String deviceChannelName = 'com.dawatime.app/device';

  final AppSettingsOpener _settings;
  final PermissionApi _api;
  final MethodChannel _channel;

  @override
  Future<bool> isExempt() async {
    try {
      return (await _api.status(Permission.ignoreBatteryOptimizations))
          .isGranted;
    } catch (e) {
      AppLogger.warning('battery exemption check failed', e);
      return false;
    }
  }

  @override
  Future<void> requestExemption() async {
    try {
      await _api.request(Permission.ignoreBatteryOptimizations);
    } catch (e) {
      AppLogger.warning('battery exemption request failed', e);
    }
  }

  @override
  Future<void> openAppSettings() async {
    try {
      await _settings.open();
    } catch (e) {
      AppLogger.warning('app settings open failed', e);
    }
  }

  @override
  Future<PhoneMaker?> maker() async {
    try {
      return phoneMakerOf(await _channel.invokeMethod<String>('manufacturer'));
    } catch (e) {
      AppLogger.warning('phone maker lookup failed', e);
      return null;
    }
  }
}
