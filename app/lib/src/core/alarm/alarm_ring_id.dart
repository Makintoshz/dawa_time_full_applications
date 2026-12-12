import 'dart:convert';

int alarmRingId({
  required String profileId,
  required DateTime scheduledAt,
  required int ring,
}) {
  var hash = 0x811C9DC5;
  for (final byte in utf8.encode('$profileId|${utcIso(scheduledAt)}|$ring')) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash & 0x7FFFFFFF;
}

String utcIso(DateTime value) {
  final utc = value.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${utc.year.toString().padLeft(4, '0')}-${two(utc.month)}-${two(utc.day)}'
      'T${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}Z';
}
