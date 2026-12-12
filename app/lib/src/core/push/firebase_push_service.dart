import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../../features/onboarding/domain/repositories/push_token_provider.dart';
import '../utils/logger.dart';

typedef FirebaseInitializer = Future<void> Function();

abstract interface class PushMessagingClient {
  Future<String?> getToken();

  Stream<String> get onTokenRefresh;
}

final class FirebaseMessagingClient implements PushMessagingClient {
  const FirebaseMessagingClient();

  @override
  // ignore: deprecated_member_use
  Future<String?> getToken() => FirebaseMessaging.instance.getToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get onTokenRefresh => FirebaseMessaging.instance.onRegistered;
}

final class FirebasePushService implements PushTokenProvider {
  FirebasePushService({
    FirebaseInitializer? initializer,
    PushMessagingClient Function()? messaging,
  }) : _initialize = initializer ?? _defaultInitialize,
       _messaging = messaging ?? (() => const FirebaseMessagingClient());

  final FirebaseInitializer _initialize;
  final PushMessagingClient Function() _messaging;
  bool _started = false;
  StreamSubscription<String>? _refreshSubscription;

  static Future<void> _defaultInitialize() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
  }

  @override
  Future<void> start(PushTokenCallback onToken) async {
    if (_started) return;
    _started = true;

    try {
      await _initialize();
    } catch (e) {
      _started = false;
      AppLogger.warning('push setup skipped: Firebase not configured', e);
      return;
    }

    try {
      final messaging = _messaging();
      _refreshSubscription = messaging.onTokenRefresh.listen(
        (token) => unawaited(onToken(token)),
        onError: (Object e) =>
            AppLogger.warning('push token refresh failed', e),
      );
      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) await onToken(token);
    } catch (e) {
      AppLogger.warning('push token unavailable', e);
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _refreshSubscription?.cancel();
    } catch (e) {
      AppLogger.warning('push token refresh stop failed', e);
    }
    _refreshSubscription = null;
    _started = false;
  }
}
