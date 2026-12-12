import 'dart:async';

import 'package:app/src/features/escalation/data/services/local_missed_dose_notifications.dart';
import 'package:app/src/features/escalation/domain/entities/dose_missed_signal.dart';
import 'package:app/src/features/escalation/domain/services/missed_dose_notifications.dart';
import 'package:app/src/features/escalation/domain/services/notification_permission_source.dart';
import 'package:app/src/features/escalation/domain/services/push_message_source.dart';
import 'package:app/src/features/escalation/presentation/bloc/notification_permission_bloc.dart';
import 'package:app/src/features/pairing/domain/services/app_settings_opener.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

final class FakeNotificationPermissionSource
    implements NotificationPermissionSource {
  FakeNotificationPermissionSource({
    this.granted = true,
    this.asked = false,
    this.grantOnRequest = true,
  });

  bool granted;
  bool asked;
  bool grantOnRequest;
  bool throws = false;
  int requests = 0;

  @override
  Future<bool> isGranted() async {
    if (throws) throw StateError('plugin missing');
    return granted;
  }

  @override
  Future<bool> request() async {
    requests++;
    granted = grantOnRequest;
    return granted;
  }

  @override
  Future<bool> wasAsked() async => asked;

  @override
  Future<void> markAsked() async => asked = true;
}

final class FakeAppSettingsOpener implements AppSettingsOpener {
  int opened = 0;

  @override
  Future<void> open() async => opened++;
}

NotificationPermissionBloc permissionBlocWith({bool granted = true}) =>
    NotificationPermissionBloc(
      source: FakeNotificationPermissionSource(granted: granted),
      settings: FakeAppSettingsOpener(),
    );

final class FakeMissedDoseNotifications implements MissedDoseNotifications {
  final List<DoseMissedSignal> shown = [];
  MissedDoseTapHandler? onTap;
  int initialized = 0;
  int initializeFailures = 0;
  String? launchedBy;

  @override
  Future<void> initialize({MissedDoseTapHandler? onTap}) async {
    if (initializeFailures > 0) {
      initializeFailures--;
      throw StateError('plugin unavailable');
    }
    initialized++;
    this.onTap = onTap;
  }

  @override
  Future<void> show(DoseMissedSignal signal) async => shown.add(signal);

  int cancelAllCalls = 0;

  @override
  Future<void> cancelAll() async => cancelAllCalls++;

  @override
  Future<String?> launchProfileId() async {
    final value = launchedBy;
    launchedBy = null;
    return value;
  }
}

final class FakePushMessageSource implements PushMessageSource {
  final StreamController<Map<String, dynamic>> foreground =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> opened =
      StreamController<Map<String, dynamic>>.broadcast();
  Map<String, dynamic>? initial;
  int presentCalls = 0;

  @override
  Stream<Map<String, dynamic>> get foregroundMessages => foreground.stream;

  @override
  Stream<Map<String, dynamic>> get openedMessages => opened.stream;

  @override
  Future<Map<String, dynamic>?> initialMessage() async => initial;

  @override
  Future<void> presentForegroundAlerts() async => presentCalls++;
}

final class ShownNotification {
  const ShownNotification(this.id, this.body, this.details, this.payload);

  final int id;
  final String body;
  final NotificationDetails details;
  final String? payload;
}

final class FakeLocalNotificationsPlugin implements LocalNotificationsPlugin {
  final List<AndroidNotificationChannel> channels = [];
  final List<ShownNotification> shown = [];
  InitializationSettings? settings;
  void Function(String? payload)? onTap;
  int initializeCalls = 0;
  String? launch;

  @override
  Future<void> initialize(
    InitializationSettings settings,
    void Function(String? payload)? onTap,
  ) async {
    initializeCalls++;
    this.settings = settings;
    this.onTap = onTap;
  }

  @override
  Future<void> createAndroidChannel(AndroidNotificationChannel channel) async =>
      channels.add(channel);

  @override
  Future<void> show({
    required int id,
    required String body,
    required NotificationDetails details,
    String? payload,
  }) async => shown.add(ShownNotification(id, body, details, payload));

  @override
  Future<String?> launchPayload() async => launch;

  int cancelAllCalls = 0;

  @override
  Future<void> cancelAll() async => cancelAllCalls++;
}
