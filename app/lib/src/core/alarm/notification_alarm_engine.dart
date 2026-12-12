import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:timezone/timezone.dart' as tz;

import 'alarm_engine.dart';

class NotificationPlugin {
  NotificationPlugin([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  Future<void> initialize(void Function(String? payload) onTap) =>
      _plugin.initialize(
        settings: const InitializationSettings(
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) => onTap(response.payload),
      );

  Future<void> schedule({
    required int id,
    required DateTime fireAt,
    required String title,
    required String body,
    required String sound,
  }) => _plugin.zonedSchedule(
    id: id,
    scheduledDate: tz.TZDateTime.from(fireAt, tz.UTC),
    notificationDetails: NotificationDetails(
      iOS: DarwinNotificationDetails(
        sound: sound,
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    ),
    androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    title: title,
    body: body,
    payload: '$id',
  );

  Future<void> cancel(int id) => _plugin.cancel(id: id);

  Future<void> cancelAll() => _plugin.cancelAll();

  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return details.notificationResponse?.payload;
  }
}

Future<void> installIosChime() async {
  final folder = Directory(
    p.join((await getLibraryDirectory()).path, 'Sounds'),
  );
  final file = File(p.join(folder.path, NotificationAlarmEngine.chimeFile));
  if (await file.exists()) return;
  await folder.create(recursive: true);
  final data = await rootBundle.load(
    'assets/sounds/${NotificationAlarmEngine.chimeFile}',
  );
  await file.writeAsBytes(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    flush: true,
  );
}

final class NotificationAlarmEngine implements AlarmEngine {
  NotificationAlarmEngine({
    NotificationPlugin? plugin,
    Future<void> Function()? installSound,
  }) : _pluginOverride = plugin,
       _installSound = installSound ?? installIosChime;

  static const String chimeFile = 'alarm_chime_ios.wav';
  static const int maxPending = 60;

  final NotificationPlugin? _pluginOverride;
  NotificationPlugin? _lazyPlugin;
  final Future<void> Function() _installSound;
  final StreamController<String> _taps = StreamController<String>.broadcast();
  bool _launchConsumed = false;

  NotificationPlugin get _plugin =>
      _pluginOverride ?? (_lazyPlugin ??= NotificationPlugin());

  @override
  int? get capacity => maxPending;

  @override
  Future<void> initialize() async {
    try {
      await _installSound();
    } catch (_) {}
    await _plugin.initialize((payload) {
      if (payload != null && payload.isNotEmpty) _taps.add(payload);
    });
  }

  @override
  Future<String> schedule(RingRequest request) async {
    await _plugin.schedule(
      id: request.ringId,
      fireAt: request.fireAt,
      title: request.title,
      body: request.body,
      sound: chimeFile,
    );
    return request.ringId.toString();
  }

  @override
  Future<void> cancel(String platformId) async {
    final id = int.tryParse(platformId);
    if (id != null) await _plugin.cancel(id);
  }

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<void> stopSound(String platformId) async {}

  @override
  Stream<String> get fired => _taps.stream;

  @override
  Future<String?> active() async {
    if (_launchConsumed) return null;
    final payload = await _plugin.launchPayload();
    if (payload != null) _launchConsumed = true;
    return payload;
  }
}
