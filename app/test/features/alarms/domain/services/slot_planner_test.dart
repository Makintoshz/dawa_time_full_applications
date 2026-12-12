import 'package:app/src/core/alarm/alarm_ring_id.dart';
import 'package:app/src/features/alarms/domain/services/slot_planner.dart';
import 'package:app/src/features/medicines/domain/entities/calendar_date.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../helpers/alarm_data.dart';

void main() {
  setUpAll(ensureTimeZoneData);

  tz.Location zone(String name) => SlotPlanner.resolveLocation([name]).location;

  group('slots and window', () {
    final now = DateTime.utc(2026, 12, 7, 4);
    final m1 = alarmMedicine(
      'm1',
      times: ['08:00', '20:00'],
      start: const CalendarDate(2026, 12, 7),
    );
    final m2 = alarmMedicine(
      'm2',
      times: ['08:00'],
      end: const CalendarDate(2026, 12, 7),
    );
    final snapshot = alarmSnapshot([m1, m2]);

    test('Riyadh: today 05:00Z and 17:00Z, tomorrow 05:00Z (M1 only) and 17:00Z, nothing past now + 48 h', () {
      final slots = SlotPlanner.slots(snapshot, zone('Asia/Riyadh'), now);
      final rings = SlotPlanner.rings(slots, confirmed: const {}, now: now);

      final ringSlots = {for (final r in rings) r.slot.scheduledAt};
      expect(ringSlots, {
        DateTime.utc(2026, 12, 7, 5),
        DateTime.utc(2026, 12, 7, 17),
        DateTime.utc(2026, 12, 8, 5),
        DateTime.utc(2026, 12, 8, 17),
      });
      final today8 = rings
          .firstWhere((r) => r.slot.scheduledAt == DateTime.utc(2026, 12, 7, 5))
          .slot;
      expect(today8.medicines.map((m) => m.id), ['m1', 'm2']);
      final tomorrow8 = rings
          .firstWhere((r) => r.slot.scheduledAt == DateTime.utc(2026, 12, 8, 5))
          .slot;
      expect(tomorrow8.medicines.map((m) => m.id), ['m1']);
      for (final r in rings) {
        expect(r.fireAt.isAfter(now), isTrue);
        expect(r.fireAt.isAfter(now.add(SlotPlanner.window)), isFalse);
      }
      expect(
        slots.any((s) => s.scheduledAt.isBefore(DateTime.utc(2026, 12, 7))),
        isTrue,
      );
      expect(
        slots
            .where((s) => s.scheduledAt.isBefore(DateTime.utc(2026, 12, 7)))
            .expand((s) => s.medicines)
            .map((m) => m.id),
        everyElement('m2'),
      );
    });

    test('two medicines at 08:00 make one slot with ring 1 at T and ring 2 at T + 15', () {
      final rings = SlotPlanner.rings(
        SlotPlanner.slots(snapshot, zone('Asia/Riyadh'), now),
        confirmed: const {},
        now: now,
      );
      final first = rings
          .where((r) => r.slot.scheduledAt == DateTime.utc(2026, 12, 7, 5))
          .toList();
      expect(first.map((r) => (r.ring, r.fireAt)), [
        (1, DateTime.utc(2026, 12, 7, 5)),
        (2, DateTime.utc(2026, 12, 7, 5, 15)),
      ]);
      expect(
        first[0].ringId,
        alarmRingId(
          profileId: tAlarmProfile,
          scheduledAt: DateTime.utc(2026, 12, 7, 5),
          ring: 1,
        ),
      );
      expect(first[0].ringId, isNot(first[1].ringId));
      final again = SlotPlanner.rings(
        SlotPlanner.slots(snapshot, zone('Asia/Riyadh'), now),
        confirmed: const {},
        now: now,
      );
      expect(again.map((r) => r.ringId), rings.map((r) => r.ringId));
    });

    test('a slot whose T just passed keeps its ring 2', () {
      final later = DateTime.utc(2026, 12, 7, 5, 1);
      final rings = SlotPlanner.rings(
        SlotPlanner.slots(snapshot, zone('Asia/Riyadh'), later),
        confirmed: const {},
        now: later,
      );
      final first = rings.where(
        (r) => r.slot.scheduledAt == DateTime.utc(2026, 12, 7, 5),
      );
      expect(first.map((r) => r.ring), [2]);
    });

    test('a fully confirmed slot is skipped; a partly confirmed one stays', () {
      final slots = SlotPlanner.slots(snapshot, zone('Asia/Riyadh'), now);
      final t = DateTime.utc(2026, 12, 7, 5);
      final partly = SlotPlanner.rings(
        slots,
        confirmed: {doseKey('m1', t)},
        now: now,
      );
      expect(partly.where((r) => r.slot.scheduledAt == t), hasLength(2));
      final full = SlotPlanner.rings(
        slots,
        confirmed: {doseKey('m1', t), doseKey('m2', t)},
        now: now,
      );
      expect(full.where((r) => r.slot.scheduledAt == t), isEmpty);
    });

    test('an end date in the past or a malformed time plans nothing', () {
      final gone = alarmSnapshot([
        alarmMedicine('old', end: const CalendarDate(2026, 12, 1)),
        alarmMedicine('bad', times: ['25:00', 'x']),
      ]);
      expect(
        SlotPlanner.rings(
          SlotPlanner.slots(gone, zone('Asia/Riyadh'), now),
          confirmed: const {},
          now: now,
        ),
        isEmpty,
      );
    });
  });

  test('London 08:00 across the March change: 08:00Z before, 07:00Z after', () {
    final london = zone('Europe/London');
    final snapshot = alarmSnapshot([
      alarmMedicine('m1'),
    ], timezone: 'Europe/London');
    final before = SlotPlanner.slots(
      snapshot,
      london,
      DateTime.utc(2027, 3, 27, 12),
    );
    expect(
      before.map((s) => s.scheduledAt),
      contains(DateTime.utc(2027, 3, 27, 8)),
    );
    expect(
      before.map((s) => s.scheduledAt),
      contains(DateTime.utc(2027, 3, 28, 7)),
    );
    expect(
      before.map((s) => s.scheduledAt),
      contains(DateTime.utc(2027, 3, 29, 7)),
    );
  });

  test('12 dose times through a week of hourly reschedules: unique ids, all in (now, now + 48 h]', () {
    final times = [
      for (var h = 0; h < 24; h += 2) '${h.toString().padLeft(2, '0')}:00',
    ];
    final snapshot = alarmSnapshot([alarmMedicine('m1', times: times)]);
    final riyadh = zone('Asia/Riyadh');
    final idToKey = <int, String>{};
    for (var hour = 0; hour < 24 * 7; hour++) {
      final now = DateTime.utc(
        2026,
        12,
        7,
      ).add(Duration(hours: hour, minutes: 7));
      final rings = SlotPlanner.rings(
        SlotPlanner.slots(snapshot, riyadh, now),
        confirmed: const {},
        now: now,
      );
      expect(rings.map((r) => r.ringId).toSet(), hasLength(rings.length));
      for (final r in rings) {
        expect(
          r.fireAt.isAfter(now) &&
              !r.fireAt.isAfter(now.add(SlotPlanner.window)),
          isTrue,
        );
        final key = '${utcIso(r.slot.scheduledAt)}|${r.ring}';
        expect(
          idToKey.putIfAbsent(r.ringId, () => key),
          key,
          reason: 'id collision',
        );
      }
      expect(rings.length, inInclusiveRange(47, 48));
    }
  });

  group('zones and retention', () {
    test('an unknown zone falls back to the device zone, then UTC', () {
      final device = SlotPlanner.resolveLocation(['Mars/Base', 'Asia/Riyadh']);
      expect((device.location.name, device.fellBack), ('Asia/Riyadh', true));
      final utc = SlotPlanner.resolveLocation(['Mars/Base', null]);
      expect((utc.location, utc.fellBack), (tz.UTC, true));
      expect(SlotPlanner.resolveLocation(['Asia/Riyadh']).fellBack, isFalse);
    });

    test('alias zones such as Asia/Kuwait resolve, so 19:05 Kuwait rings at 16:05Z, not 19:05Z', () {
      final kuwait = SlotPlanner.resolveLocation(['Asia/Kuwait']);
      expect(kuwait.fellBack, isFalse);
      expect(
        tz.TZDateTime(kuwait.location, 2026, 12, 11, 19, 5).toUtc(),
        DateTime.utc(2026, 12, 11, 16, 5),
      );
    });

    test('a confirmation is kept until the end of the next local day', () {
      expect(
        SlotPlanner.keepUntil(
          DateTime.utc(2026, 12, 7, 5),
          zone('Asia/Riyadh'),
        ),
        DateTime.utc(2026, 12, 8, 21),
      );
      expect(
        SlotPlanner.keepUntil(
          DateTime.utc(2026, 12, 7, 22),
          zone('Asia/Riyadh'),
        ),
        DateTime.utc(2026, 12, 9, 21),
      );
    });
  });
}
