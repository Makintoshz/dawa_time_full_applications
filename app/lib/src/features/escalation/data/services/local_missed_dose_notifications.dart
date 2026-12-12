import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../domain/entities/dose_missed_signal.dart';
import '../../domain/services/missed_dose_notifications.dart';
import 'missed_dose_texts.dart';

abstract interface class LocalNotificationsPlugin {
  Future<void> initialize(
    InitializationSettings settings,
    void Function(String? payload)? onTap,
  );

  Future<void> createAndroidChannel(AndroidNotificationChannel channel);

  Future<void> show({
    required int id,
    required String body,
    required NotificationDetails details,
    String? payload,
  });

  Future<String?> launchPayload();

  Future<void> cancelAll();
}

final class FlutterLocalNotificationsAdapter
    implements LocalNotificationsPlugin {
  FlutterLocalNotificationsAdapter([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  @override
  Future<void> initialize(
    InitializationSettings settings,
    void Function(String? payload)? onTap,
  ) => _plugin.initialize(
    settings: settings,
    onDidReceiveNotificationResponse: onTap == null
        ? null
        : (response) => onTap(response.payload),
  );

  @override
  Future<void> createAndroidChannel(AndroidNotificationChannel channel) async =>
      _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);

  @override
  Future<void> show({
    required int id,
    required String body,
    required NotificationDetails details,
    String? payload,
  }) => _plugin.show(
    id: id,
    body: body,
    notificationDetails: details,
    payload: payload,
  );

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return details.notificationResponse?.payload;
  }
}

final class LocalMissedDoseNotifications implements MissedDoseNotifications {
  LocalMissedDoseNotifications({required this._plugin, required this._texts});

  static const String channelId = 'dose_missed';

  final LocalNotificationsPlugin _plugin;
  final MissedDoseTexts _texts;
  Future<void>? _ready;
  bool _launchConsumed = false;

  static const InitializationSettings _settings = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    iOS: DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
    ),
  );

  @override
  Future<void> initialize({MissedDoseTapHandler? onTap}) =>
      _ready ??= _setUp(onTap);

  Future<void> _setUp(MissedDoseTapHandler? onTap) async {
    await _plugin.initialize(
      _settings,
      onTap == null
          ? null
          : (payload) {
              if (payload != null && payload.isNotEmpty) onTap(payload);
            },
    );
    await _plugin.createAndroidChannel(
      AndroidNotificationChannel(
        channelId,
        _texts.channelName,
        importance: Importance.high,
      ),
    );
  }

  @override
  Future<void> show(DoseMissedSignal signal) async {
    await initialize();
    await _plugin.show(
      id: signal.notificationId,
      body: _texts.body,
      details: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          _texts.channelName,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.public,
        ),
      ),
      payload: signal.profileId,
    );
  }

  @override
  Future<void> cancelAll() async {
    await initialize();
    await _plugin.cancelAll();
  }

  @override
  Future<String?> launchProfileId() async {
    if (_launchConsumed) return null;
    final payload = await _plugin.launchPayload();
    if (payload == null || payload.isEmpty) return null;
    _launchConsumed = true;
    return payload;
  }
}
