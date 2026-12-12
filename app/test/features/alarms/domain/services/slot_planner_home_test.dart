import 'package:app/src/features/alarms/domain/services/slot_planner.dart';
import 'package:app/src/features/medicines/domain/entities/calendar_date.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../helpers/alarm_data.dart';

void main() {
  late tz.Location riyadh;

  setUpAll(() {
    ensureTimeZoneData();
    riyadh = tz.getLocation('Asia/Riyadh');
  });

  DateTime at(int hour, [int minute = 0, int day = 7]) =>
      DateTime.utc(2026, 12, day, hour - 3, minute);

  final snapshot = alarmSnapshot([
    alarmMedicine('m1', times: ['08:00'], photoId: 'ph1'),
    alarmMedicine('m2', times: ['14:00']),
    alarmMedicine('m3', times: ['20:00']),
  ]);

  String key(String id, DateTime t) => doseKey(id, t);

  group('SlotPlanner.home', () {
    test('07:00: next 08:00, today 14:00 and 20:00 (future), refresh at 08:00, local hour and minute', () {
      final now = at(7);
      final home = SlotPlanner.home(
        SlotPlanner.slots(snapshot, riyadh, now),
        confirmed: const {},
        now: now,
        location: riyadh,
        photoPaths: const {'ph1': '/p/ph1.jpg'},
      );

      expect(home.next!.slot.scheduledAt, at(8));
      expect((home.next!.hour, home.next!.minute), (8, 0));
      expect(home.nextIsLaterDay, isFalse);
      expect(home.today.map((s) => (s.hour, s.past)), [
        (14, false),
        (20, false),
      ]);
      expect(home.refreshAt, at(8));
      expect(home.photoPathOf(home.next!.slot), '/p/ph1.jpg');
    });

    test('08:00 confirmed: next 14:00, list 20:00', () {
      final now = at(7);
      final home = SlotPlanner.home(
        SlotPlanner.slots(snapshot, riyadh, now),
        confirmed: {key('m1', at(8))},
        now: now,
        location: riyadh,
      );
      expect(home.next!.hour, 14);
      expect(home.today.map((s) => s.hour), [20]);
    });

    test(
      'exactly at 14:00 the 14:00 slot is past (late) and the next is 20:00',
      () {
        final before = at(13, 59);
        final at14 = at(14);
        List<int> hoursOf(DateTime now) => [
          for (final s in SlotPlanner.home(
            SlotPlanner.slots(snapshot, riyadh, now),
            confirmed: {key('m1', at(8))},
            now: now,
            location: riyadh,
          ).today)
            s.hour,
        ];

        final early = SlotPlanner.home(
          SlotPlanner.slots(snapshot, riyadh, before),
          confirmed: {key('m1', at(8))},
          now: before,
          location: riyadh,
        );
        expect(early.next!.hour, 14);
        expect(early.refreshAt, at14);
        expect(hoursOf(before), [20]);

        final late = SlotPlanner.home(
          SlotPlanner.slots(snapshot, riyadh, at14),
          confirmed: {key('m1', at(8))},
          now: at14,
          location: riyadh,
        );
        expect(late.next!.hour, 20);
        expect(late.today.map((s) => (s.hour, s.past)), [(14, true)]);
      },
    );

    test('09:00 with 08:00 unconfirmed: 08:00 is a past row of today', () {
      final now = at(9);
      final home = SlotPlanner.home(
        SlotPlanner.slots(snapshot, riyadh, now),
        confirmed: const {},
        now: now,
        location: riyadh,
      );
      expect(home.next!.hour, 14);
      expect(home.today.map((s) => (s.hour, s.past)), [(8, true), (20, false)]);
    });

    test('all of today confirmed: next is tomorrow 08:00 (later day), today empty, refresh at local midnight', () {
      final now = at(7);
      final home = SlotPlanner.home(
        SlotPlanner.slots(snapshot, riyadh, now),
        confirmed: {key('m1', at(8)), key('m2', at(14)), key('m3', at(20))},
        now: now,
        location: riyadh,
      );
      expect(home.next!.slot.scheduledAt, at(8, 0, 8));
      expect(home.nextIsLaterDay, isTrue);
      expect(home.nextLaterDate, isNull, reason: 'tomorrow shows «بكرة»');
      expect(home.today, isEmpty);
      expect(home.refreshAt, DateTime.utc(2026, 12, 7, 21));
    });

    test('a partly confirmed slot stays (planner rule)', () {
      final shared = alarmSnapshot([
        alarmMedicine('a', times: ['08:00']),
        alarmMedicine('b', times: ['08:00']),
      ]);
      final now = at(7);
      final home = SlotPlanner.home(
        SlotPlanner.slots(shared, riyadh, now),
        confirmed: {key('a', at(8))},
        now: now,
        location: riyadh,
      );
      expect(home.next!.slot.scheduledAt, at(8));
      expect(home.next!.slot.medicines.map((m) => m.id), ['a', 'b']);
    });

    test('empty copy: no next, no today, refresh at local midnight', () {
      final now = at(7);
      final home = SlotPlanner.home(
        SlotPlanner.slots(alarmSnapshot(const []), riyadh, now),
        confirmed: const {},
        now: now,
        location: riyadh,
      );
      expect(home.next, isNull);
      expect(home.today, isEmpty);
      expect(home.refreshAt, DateTime.utc(2026, 12, 7, 21));
    });

    test('every slot of the next 48 h confirmed: no next (the empty text), refresh at midnight', () {
      final now = at(7);
      final slots = SlotPlanner.slots(snapshot, riyadh, now);
      final home = SlotPlanner.home(
        slots,
        confirmed: {
          for (final s in slots)
            for (final m in s.medicines) key(m.id, s.scheduledAt),
        },
        now: now,
        location: riyadh,
      );
      expect(home.next, isNull);
      expect(home.today, isEmpty);
    });

    test('a slot beyond 48 h is never next', () {
      final weekly = alarmSnapshot([
        alarmMedicine('w', times: ['06:00']),
      ]);
      final now = at(7);
      final slots = SlotPlanner.slots(weekly, riyadh, now);
      final home = SlotPlanner.home(
        slots,
        confirmed: {
          for (final s in slots)
            if (s.scheduledAt.isBefore(at(6, 0, 9))) key('w', s.scheduledAt),
        },
        now: now,
        location: riyadh,
      );
      expect(home.next!.slot.scheduledAt, at(6, 0, 9));
      expect(home.nextIsLaterDay, isTrue);
      expect(home.nextLaterDate, const CalendarDate(2026, 12, 9));
    });

    test('a slot of yesterday is never in today', () {
      final now = at(1, 0, 8);
      final home = SlotPlanner.home(
        SlotPlanner.slots(snapshot, riyadh, now),
        confirmed: const {},
        now: now,
        location: riyadh,
      );
      expect(home.today.map((s) => s.slot.scheduledAt), [
        at(14, 0, 8),
        at(20, 0, 8),
      ]);
      expect(home.next!.slot.scheduledAt, at(8, 0, 8));
      expect(home.nextIsLaterDay, isFalse);
    });
  });
}
