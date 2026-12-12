import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../../../../core/push/firebase_push_service.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/services/push_message_source.dart';

final class FirebasePushMessageSource implements PushMessageSource {
  FirebasePushMessageSource({FirebaseInitializer? initializer})
    : _initialize = initializer ?? _defaultInitialize;

  final FirebaseInitializer _initialize;

  static Future<void> _defaultInitialize() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
  }

  Future<bool> _ready() async {
    try {
      await _initialize();
      return true;
    } catch (e) {
      AppLogger.warning('follower push skipped: Firebase not configured', e);
      return false;
    }
  }

  Stream<Map<String, dynamic>> _guarded(
    Stream<RemoteMessage> Function() messages,
  ) => Stream.fromFuture(_ready()).asyncExpand(
    (ready) => ready
        ? messages().map((message) => message.data)
        : const Stream<Map<String, dynamic>>.empty(),
  );

  @override
  Stream<Map<String, dynamic>> get foregroundMessages =>
      _guarded(() => FirebaseMessaging.onMessage);

  @override
  Stream<Map<String, dynamic>> get openedMessages =>
      _guarded(() => FirebaseMessaging.onMessageOpenedApp);

  @override
  Future<Map<String, dynamic>?> initialMessage() async {
    if (!await _ready()) return null;
    try {
      return (await FirebaseMessaging.instance.getInitialMessage())?.data;
    } catch (e) {
      AppLogger.warning('initial push unreadable', e);
      return null;
    }
  }

  @override
  Future<void> presentForegroundAlerts() async {
    if (!await _ready()) return;
    try {
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
            alert: true,
            sound: true,
          );
    } catch (e) {
      AppLogger.warning('foreground alert options failed', e);
    }
  }
}
