import 'dart:async';

import 'package:app/src/core/push/firebase_push_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMessaging implements PushMessagingClient {
  _FakeMessaging(this.token);

  final String? token;
  final refresh = StreamController<String>.broadcast();
  int getTokenCalls = 0;

  @override
  Future<String?> getToken() async {
    getTokenCalls++;
    return token;
  }

  @override
  Stream<String> get onTokenRefresh => refresh.stream;
}

void main() {
  test('skips quietly when Firebase is not configured', () async {
    var messagingUsed = false;
    final service = FirebasePushService(
      initializer: () async => throw Exception('no google-services.json'),
      messaging: () {
        messagingUsed = true;
        return _FakeMessaging('t');
      },
    );
    final received = <String>[];

    await service.start((token) async => received.add(token));

    expect(received, isEmpty);
    expect(messagingUsed, isFalse);
  });

  test('delivers the current token and every rotation', () async {
    final messaging = _FakeMessaging('token-1');
    final service = FirebasePushService(
      initializer: () async {},
      messaging: () => messaging,
    );
    final received = <String>[];

    await service.start((token) async => received.add(token));
    messaging.refresh.add('token-2');
    await Future<void>.delayed(Duration.zero);

    expect(received, ['token-1', 'token-2']);
    await service.stop();
  });

  test('starting twice does not subscribe twice', () async {
    final messaging = _FakeMessaging('token-1');
    final service = FirebasePushService(
      initializer: () async {},
      messaging: () => messaging,
    );
    final received = <String>[];

    await service.start((token) async => received.add(token));
    await service.start((token) async => received.add(token));

    expect(messaging.getTokenCalls, 1);
    expect(received, ['token-1']);
    await service.stop();
  });

  test('a null token is not delivered', () async {
    final service = FirebasePushService(
      initializer: () async {},
      messaging: () => _FakeMessaging(null),
    );
    final received = <String>[];

    await service.start((token) async => received.add(token));

    expect(received, isEmpty);
    await service.stop();
  });
}
