abstract interface class PushMessageSource {
  Stream<Map<String, dynamic>> get foregroundMessages;

  Stream<Map<String, dynamic>> get openedMessages;

  Future<Map<String, dynamic>?> initialMessage();

  Future<void> presentForegroundAlerts();
}
