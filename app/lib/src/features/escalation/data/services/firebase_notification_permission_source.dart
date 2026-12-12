import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/push/firebase_push_service.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/services/notification_permission_source.dart';

final class FirebaseNotificationPermissionSource
    implements NotificationPermissionSource {
  FirebaseNotificationPermissionSource({
    required this._prefs,
    FirebaseInitializer? initializer,
  }) : _initialize = initializer ?? _defaultInitialize;

  static const String askedKey = 'notification_permission_asked';

  final SharedPreferences _prefs;
  final FirebaseInitializer _initialize;

  static Future<void> _defaultInitialize() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
  }

  static bool _granted(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;

  @override
  Future<bool> isGranted() async {
    try {
      await _initialize();
      return _granted(
        await FirebaseMessaging.instance.getNotificationSettings(),
      );
    } catch (e) {
      AppLogger.warning('notification permission unreadable', e);
      return false;
    }
  }

  @override
  Future<bool> request() async {
    try {
      await _initialize();
      return _granted(await FirebaseMessaging.instance.requestPermission());
    } catch (e) {
      AppLogger.warning('notification permission request failed', e);
      return false;
    }
  }

  @override
  Future<bool> wasAsked() async => _prefs.getBool(askedKey) ?? false;

  @override
  Future<void> markAsked() => _prefs.setBool(askedKey, true);
}
