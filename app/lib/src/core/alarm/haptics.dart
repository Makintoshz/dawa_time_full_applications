import 'package:flutter/services.dart';

abstract interface class Haptics {
  Future<void> success();
}

final class SystemHaptics implements Haptics {
  const SystemHaptics();

  @override
  Future<void> success() => HapticFeedback.successNotification();
}
