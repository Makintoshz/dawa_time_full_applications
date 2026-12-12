import 'dart:ui' show FlutterView;

import 'package:flutter/semantics.dart';

abstract interface class Announcer {
  Future<void> announce(
    FlutterView view,
    String message,
    TextDirection direction,
  );
}

final class SemanticsAnnouncer implements Announcer {
  const SemanticsAnnouncer();

  @override
  Future<void> announce(
    FlutterView view,
    String message,
    TextDirection direction,
  ) => SemanticsService.sendAnnouncement(view, message, direction);
}
