typedef PushTokenCallback = Future<void> Function(String pushToken);

abstract interface class PushTokenProvider {
  Future<void> start(PushTokenCallback onToken);

  Future<void> stop();
}
