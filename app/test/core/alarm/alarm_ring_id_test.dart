import 'package:app/src/core/alarm/alarm_ring_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t = DateTime.utc(2026, 12, 7, 5);

  test('utcIso prints whole seconds with Z, from any zone', () {
    expect(utcIso(t), '2026-12-07T05:00:00Z');
    expect(
      utcIso(DateTime.utc(2026, 1, 2, 3, 4, 5, 678)),
      '2026-01-02T03:04:05Z',
    );
    expect(utcIso(t.toLocal()), '2026-12-07T05:00:00Z');
  });

  test('FNV-1a over "profile|scheduledAt|ring", masked to 31 bits', () {
    var hash = 0x811C9DC5;
    for (final byte in 'p|2026-12-07T05:00:00Z|1'.codeUnits) {
      hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
    }
    expect(
      alarmRingId(profileId: 'p', scheduledAt: t, ring: 1),
      hash & 0x7FFFFFFF,
    );
  });

  test(
    'stable across calls, differs by ring, slot and profile, always 31-bit',
    () {
      final a = alarmRingId(profileId: 'p1', scheduledAt: t, ring: 1);
      expect(alarmRingId(profileId: 'p1', scheduledAt: t, ring: 1), a);
      expect(
        alarmRingId(profileId: 'p1', scheduledAt: t.toLocal(), ring: 1),
        a,
      );
      expect(alarmRingId(profileId: 'p1', scheduledAt: t, ring: 2), isNot(a));
      expect(alarmRingId(profileId: 'p2', scheduledAt: t, ring: 1), isNot(a));
      expect(
        alarmRingId(
          profileId: 'p1',
          scheduledAt: t.add(const Duration(minutes: 1)),
          ring: 1,
        ),
        isNot(a),
      );
      expect(a, inInclusiveRange(0, 0x7FFFFFFF));
    },
  );
}
