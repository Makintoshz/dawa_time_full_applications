import 'package:flutter/services.dart';
import 'package:flutter_alarmkit/flutter_alarmkit.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../features/pairing/domain/services/app_settings_opener.dart';
import '../utils/logger.dart';
import 'alarm_permission.dart';
import 'platform_info.dart';

AlarmPermissionService alarmPermissionServiceFor(
  PlatformInfo info, {
  required AppSettingsOpener settings,
}) {
  if (info.isAndroid) return AndroidAlarmPermissionService();
  if (info.isIos) {
    return IosAlarmPermissionService(
      withAlarmKit: info.hasAlarmKit,
      settings: settings,
    );
  }
  return const NoAlarmPermissionService();
}

Future<List<AlarmPermission>> _collectMissing(
  Map<AlarmPermission, Future<bool> Function()> checks,
) async {
  final missing = <AlarmPermission>[];
  for (final MapEntry(key: permission, value: check) in checks.entries) {
    try {
      if (!await check()) missing.add(permission);
    } catch (e) {
      AppLogger.warning('permission check failed: ${permission.name}', e);
      missing.add(permission);
    }
  }
  return missing;
}

class PermissionApi {
  const PermissionApi();

  Future<PermissionStatus> status(Permission permission) => permission.status;

  Future<PermissionStatus> request(Permission permission) =>
      permission.request();

  Future<bool> openSettings() => openAppSettings();
}

final class AndroidAlarmPermissionService implements AlarmPermissionService {
  AndroidAlarmPermissionService({
    this._api = const PermissionApi(),
    this._channel = const MethodChannel(fullScreenChannelName),
  });

  static const String fullScreenChannelName =
      'com.dawatime.app/full_screen_intent';

  final PermissionApi _api;
  final MethodChannel _channel;

  @override
  Future<List<AlarmPermission>> missing() => _collectMissing({
    AlarmPermission.notification: () async =>
        (await _api.status(Permission.notification)).isGranted,
    AlarmPermission.exactAlarm: () async =>
        (await _api.status(Permission.scheduleExactAlarm)).isGranted,
    AlarmPermission.fullScreen: () async =>
        await _channel.invokeMethod<bool>('canUse') ?? false,
  });

  @override
  Future<void> request(AlarmPermission permission) async {
    try {
      switch (permission) {
        case AlarmPermission.notification:
          await _requestOrOpen(Permission.notification);
        case AlarmPermission.exactAlarm:
          await _requestOrOpen(Permission.scheduleExactAlarm);
        case AlarmPermission.fullScreen:
          await _channel.invokeMethod<void>('openSettings');
        case AlarmPermission.alarmKit:
          break;
      }
    } catch (e) {
      AppLogger.warning('permission request failed: ${permission.name}', e);
    }
  }

  Future<void> _requestOrOpen(Permission permission) async {
    if ((await _api.status(permission)).isPermanentlyDenied) {
      await _api.openSettings();
      return;
    }
    await _api.request(permission);
  }
}

class IosPermissionApi {
  IosPermissionApi({
    FlutterLocalNotificationsPlugin? notifications,
    FlutterAlarmkit? alarmKit,
  }) : _notifications = notifications ?? FlutterLocalNotificationsPlugin(),
       _alarmKit = alarmKit ?? FlutterAlarmkit();

  final FlutterLocalNotificationsPlugin _notifications;
  final FlutterAlarmkit _alarmKit;

  IOSFlutterLocalNotificationsPlugin? get _ios => _notifications
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  Future<bool> notificationsEnabled() async =>
      (await _ios?.checkPermissions())?.isEnabled ?? false;

  Future<bool> requestNotifications() async =>
      await _ios?.requestPermissions(alert: true, sound: true, badge: true) ??
      false;

  Future<void> openNotificationSettings() async =>
      _ios?.openAppNotificationSettings();

  Future<AlarmAuthorizationState> alarmKitState() =>
      _alarmKit.getAuthorizationState();

  Future<bool> requestAlarmKit() => _alarmKit.requestAuthorization();
}

final class IosAlarmPermissionService implements AlarmPermissionService {
  IosAlarmPermissionService({
    required this._withAlarmKit,
    required this._settings,
    IosPermissionApi? api,
  }) : _apiOverride = api;

  final bool _withAlarmKit;
  final AppSettingsOpener _settings;
  final IosPermissionApi? _apiOverride;
  IosPermissionApi? _lazyApi;

  IosPermissionApi get _api =>
      _apiOverride ?? (_lazyApi ??= IosPermissionApi());

  @override
  Future<List<AlarmPermission>> missing() => _collectMissing({
    AlarmPermission.notification: _api.notificationsEnabled,
    if (_withAlarmKit)
      AlarmPermission.alarmKit: () async =>
          await _api.alarmKitState() == AlarmAuthorizationState.authorized,
  });

  @override
  Future<void> request(AlarmPermission permission) async {
    try {
      switch (permission) {
        case AlarmPermission.notification:
          if (!await _api.requestNotifications()) {
            await _api.openNotificationSettings();
          }
        case AlarmPermission.alarmKit:
          if (await _api.alarmKitState() == AlarmAuthorizationState.denied) {
            await _settings.open();
          } else {
            await _api.requestAlarmKit();
          }
        case AlarmPermission.exactAlarm || AlarmPermission.fullScreen:
          break;
      }
    } catch (e) {
      AppLogger.warning('permission request failed: ${permission.name}', e);
    }
  }
}

final class NoAlarmPermissionService implements AlarmPermissionService {
  const NoAlarmPermissionService();

  @override
  Future<List<AlarmPermission>> missing() async => const [];

  @override
  Future<void> request(AlarmPermission permission) async {}
}
