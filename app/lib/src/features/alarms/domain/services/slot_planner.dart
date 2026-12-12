import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/alarm/alarm_ring_id.dart';
import '../../../medicines/domain/entities/calendar_date.dart';
import '../../../medicines/domain/entities/medicine.dart';
import '../../../sync/domain/entities/parent_snapshot.dart';
import '../entities/dose_slot.dart';
import '../entities/parent_doses.dart';

typedef PlannedRing = ({DoseSlot slot, int ring, int ringId, DateTime fireAt});

void ensureTimeZoneData() {
  if (_zonesLoaded) return;
  tz_data.initializeTimeZones();
  _zonesLoaded = true;
}

bool _zonesLoaded = false;

String doseKey(String medicineId, DateTime scheduledAt) =>
    '$medicineId|${utcIso(scheduledAt)}';

abstract final class SlotPlanner {
  static const Duration window = Duration(hours: 48);
  static const Duration reRing = Duration(minutes: 15);

  static ({tz.Location location, bool fellBack}) resolveLocation(
    List<String?> candidates,
  ) {
    ensureTimeZoneData();
    for (final (index, name) in candidates.indexed) {
      if (name == null || name.isEmpty) continue;
      try {
        return (location: tz.getLocation(name), fellBack: index > 0);
      } catch (_) {
        continue;
      }
    }
    return (location: tz.UTC, fellBack: true);
  }

  static CalendarDate localDate(DateTime instant, tz.Location location) {
    final local = tz.TZDateTime.from(instant, location);
    return CalendarDate(local.year, local.month, local.day);
  }

  static DateTime keepUntil(DateTime scheduledAt, tz.Location location) {
    final date = localDate(scheduledAt, location);
    return tz.TZDateTime(location, date.year, date.month, date.day + 2).toUtc();
  }

  static List<DoseSlot> slots(
    ParentSnapshot snapshot,
    tz.Location location,
    DateTime now,
  ) {
    final today = localDate(now, location);
    final byTime = <DateTime, List<Medicine>>{};
    for (var offset = -1; offset <= 2; offset++) {
      final day = DateTime.utc(today.year, today.month, today.day + offset);
      final date = CalendarDate(day.year, day.month, day.day);
      for (final medicine in snapshot.medicines) {
        if (date.isBefore(medicine.startDate)) continue;
        final end = medicine.endDate;
        if (end != null && end.isBefore(date)) continue;
        for (final time in medicine.doseTimes) {
          final parsed = _parseTime(time);
          if (parsed == null) continue;
          final scheduledAt = tz.TZDateTime(
            location,
            date.year,
            date.month,
            date.day,
            parsed.$1,
            parsed.$2,
          ).toUtc();
          final key = DateTime.utc(
            scheduledAt.year,
            scheduledAt.month,
            scheduledAt.day,
            scheduledAt.hour,
            scheduledAt.minute,
          );
          final list = byTime.putIfAbsent(key, () => []);
          if (!list.any((m) => m.id == medicine.id)) list.add(medicine);
        }
      }
    }
    final times = byTime.keys.toList()..sort();
    return [
      for (final time in times)
        DoseSlot(
          profileId: snapshot.profileId,
          scheduledAt: time,
          medicines: List.unmodifiable(byTime[time]!),
        ),
    ];
  }

  static List<PlannedRing> rings(
    List<DoseSlot> slots, {
    required Set<String> confirmed,
    required DateTime now,
  }) {
    final until = now.add(window);
    final planned = <PlannedRing>[];
    for (final slot in slots) {
      if (slot.medicines.every(
        (m) => confirmed.contains(doseKey(m.id, slot.scheduledAt)),
      )) {
        continue;
      }
      for (final ring in const [1, 2]) {
        final fireAt = ring == 1
            ? slot.scheduledAt
            : slot.scheduledAt.add(reRing);
        if (!fireAt.isAfter(now) || fireAt.isAfter(until)) continue;
        planned.add((
          slot: slot,
          ring: ring,
          ringId: alarmRingId(
            profileId: slot.profileId,
            scheduledAt: slot.scheduledAt,
            ring: ring,
          ),
          fireAt: fireAt,
        ));
      }
    }
    planned.sort((a, b) {
      final byTime = a.fireAt.compareTo(b.fireAt);
      return byTime != 0 ? byTime : a.ringId.compareTo(b.ringId);
    });
    return planned;
  }

  static ParentDoses home(
    List<DoseSlot> slots, {
    required Set<String> confirmed,
    required DateTime now,
    required tz.Location location,
    Map<String, String> photoPaths = const {},
  }) {
    final until = now.add(window);
    final today = localDate(now, location);
    HomeSlot? next;
    var nextIsLaterDay = false;
    CalendarDate? nextLaterDate;
    final open = [
      for (final slot in slots)
        if (!slot.medicines.every(
          (m) => confirmed.contains(doseKey(m.id, slot.scheduledAt)),
        ))
          slot,
    ]..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));

    HomeSlot homeSlot(DoseSlot slot) {
      final local = tz.TZDateTime.from(slot.scheduledAt, location);
      return HomeSlot(
        slot: slot,
        hour: local.hour,
        minute: local.minute,
        past: !slot.scheduledAt.isAfter(now),
      );
    }

    for (final slot in open) {
      if (slot.scheduledAt.isAfter(now) && !slot.scheduledAt.isAfter(until)) {
        next = homeSlot(slot);
        final date = localDate(slot.scheduledAt, location);
        nextIsLaterDay = date != today;
        final tomorrow = DateTime.utc(today.year, today.month, today.day + 1);
        if (nextIsLaterDay &&
            date != CalendarDate(tomorrow.year, tomorrow.month, tomorrow.day)) {
          nextLaterDate = date;
        }
        break;
      }
    }
    final todaySlots = [
      for (final slot in open)
        if (slot != next?.slot &&
            localDate(slot.scheduledAt, location) == today)
          homeSlot(slot),
    ];
    final tomorrowStart = tz.TZDateTime(
      location,
      today.year,
      today.month,
      today.day + 1,
    ).toUtc();
    final nextAt = next?.slot.scheduledAt;
    return ParentDoses(
      next: next,
      nextIsLaterDay: nextIsLaterDay,
      nextLaterDate: nextLaterDate,
      today: List.unmodifiable(todaySlots),
      photoPaths: photoPaths,
      refreshAt: nextAt != null && nextAt.isBefore(tomorrowStart)
          ? nextAt
          : tomorrowStart,
    );
  }

  static (int, int)? _parseTime(String value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value);
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) return null;
    return (hour, minute);
  }
}
