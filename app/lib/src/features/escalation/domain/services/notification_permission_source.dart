abstract interface class NotificationPermissionSource {
  Future<bool> isGranted();

  Future<bool> request();

  Future<bool> wasAsked();

  Future<void> markAsked();
}
