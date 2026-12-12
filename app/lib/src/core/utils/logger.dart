import 'dart:developer' as developer;

abstract final class AppLogger {
  static void info(String message) => developer.log(message, name: 'dawa');

  static void warning(String message, [Object? error]) => developer.log(
    message,
    name: 'dawa',
    level: 900,
    error: error?.runtimeType,
  );
}
