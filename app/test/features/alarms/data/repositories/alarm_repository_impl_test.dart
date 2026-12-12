import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/storage/app_database.dart';
import 'package:app/src/features/alarms/data/datasources/alarm_local_datasource.dart';
import 'package:app/src/features/alarms/data/repositories/alarm_repository_impl.dart';
import 'package:app/src/features/alarms/data/services/alarm_texts.dart';
import 'package:app/src/features/alarms/domain/entities/alarm_slot.dart';
import 'package:app/src/features/alarms/domain/entities/parent_doses.dart';
import 'package:app/src/features/alarms/domain/entities/scheduled_ring.dart';
import 'package:app/src/features/alarms/domain/services/slot_planner.dart';
import 'package:app/src/features/medicines/domain/entities/calendar_date.dart';
import 'package:app/src/features/sync/domain/entities/parent_snapshot.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/alarm_data.dart';
import '../../../../helpers/alarm_fakes.dart';
import '../../../../helpers/test_database.dart';

class _Local implements AlarmLocalDataSource {
  _Local(this.inner);

  final AlarmLocalDataSource inner;
  bool failConfirmations = false;
  bool failSaveRing = false;
  bool failClear = false;

  @override
  Future<List<ScheduledRing>> readRings() => inner.readRings();

  @override
  Future<ScheduledRing?> ringByPlatformId(String platformId) =>
      inner.ringByPlatformId(platformId);

  @override
  Future<void> saveRing(ScheduledRing ring) {
    if (failSaveRing) throw const CacheException();
    return inner.saveRing(ring);
  }

  @override
  Future<void> deleteRing(int ringId) => inner.deleteRing(ringId);

  @override
  Future<void> deleteAllRings() => inner.deleteAllRings();

  @override
  Future<Set<String>> confirmedKeys() => inner.confirmedKeys();

  @override
  Future<void> saveConfirmations(List<LocalConfirmation> confirmations) {
    if (failConfirmations) throw const CacheException();
    return inner.saveConfirmations(confirmations);
  }

  @override
  Future<void> purgeConfirmations(DateTime now) =>
      inner.purgeConfirmations(now);

  @override
  Future<void> clearConfirmations() {
    if (failClear) throw const CacheException();
    return inner.clearConfirmations();
  }
}

void main() {
  late AppDatabase database;
  late _Local local;
  late FakeAlarmEngine engine;
  late DateTime now;
  late Result<ParentSnapshot?> snapshot;
  late String? paired;

  final start = DateTime.utc(2026, 12, 7, 4);
  final t8 = DateTime.utc(2026, 12, 7, 5);
  final t20 = DateTime.utc(2026, 12, 7, 17);

  setUp(() {
    database = inMemoryAppDatabase();
    local = _Local(AlarmLocalDataSourceImpl(database));
    engine = FakeAlarmEngine();
    now = start;
    paired = tAlarmProfile;
    snapshot = Ok(
      alarmSnapshot([
        alarmMedicine(
          'm1',
          times: ['08:00', '20:00'],
          name: 'دواء الضغط',
          photoId: 'ph1',
        ),
        alarmMedicine('m2', times: ['08:00'], name: 'دواء السكر'),
      ]),
    );
  });

  tearDown(() => database.close());

  AlarmRepositoryImpl build({FakeAlarmEngine? with_}) => AlarmRepositoryImpl(
    engine: with_ ?? engine,
    local: local,
    readSnapshot: () async => snapshot,
    deviceZone: () async => 'Asia/Riyadh',
    pairedProfileId: () async => paired,
    texts: LocalizedAlarmTexts(locale: const Locale('ar')),
    clock: () => now,
  );

  Future<List<ScheduledRing>> rows() => local.readRings();

  group('reschedule', () {
    test('schedules every ring of the window and stores its row; the engine initializes once', () async {
      final repository = build();
      expect((await repository.reschedule()).isSuccess, isTrue);

      expect(engine.scheduled, hasLength(8));
      final stored = await rows();
      expect(stored, hasLength(8));
      expect(stored.first.scheduledAt, t8);
      expect(stored.first.body, 'دواء الضغط، دواء السكر');
      expect(engine.scheduled[stored.first.platformId]!.title, 'وقت الدواء');

      await repository.reschedule();
      expect(engine.initializations, 1);
      expect(
        engine.calls.where((c) => c.startsWith('schedule')),
        hasLength(8),
        reason: 'nothing re-armed',
      );
    });

    test('a snapshot without 20:00 cancels the 20:00 rings; an empty copy leaves zero', () async {
      final repository = build();
      await repository.reschedule();

      snapshot = Ok(
        alarmSnapshot([
          alarmMedicine('m1', name: 'دواء الضغط'),
          alarmMedicine('m2', name: 'دواء السكر'),
        ]),
      );
      await repository.reschedule();
      expect((await rows()).map((r) => r.scheduledAt.hour).toSet(), {5});
      expect(engine.scheduled, hasLength(4));

      snapshot = Ok(alarmSnapshot(const []));
      await repository.reschedule();
      expect(await rows(), isEmpty);
      expect(engine.scheduled, isEmpty);
    });

    test('no local copy at all keeps zero rings', () async {
      final repository = build();
      await repository.reschedule();
      snapshot = const Ok(null);
      await repository.reschedule();
      expect(engine.scheduled, isEmpty);
      expect(await rows(), isEmpty);
    });

    test(
      'an unreadable copy changes nothing and answers the failure',
      () async {
        final repository = build();
        await repository.reschedule();
        snapshot = const Err(CacheFailure());
        expect(
          (await repository.reschedule()).failureOrNull,
          const CacheFailure(),
        );
        expect(engine.scheduled, hasLength(8));
      },
    );

    test('a renamed medicine re-arms its rings with the new body', () async {
      final repository = build();
      await repository.reschedule();
      snapshot = Ok(
        alarmSnapshot([
          alarmMedicine('m1', times: ['08:00', '20:00'], name: 'دواء القلب'),
          alarmMedicine('m2', times: ['08:00'], name: 'دواء السكر'),
        ]),
      );
      await repository.reschedule();
      expect(engine.calls.where((c) => c.startsWith('cancel')), hasLength(8));
      expect((await rows()).first.body, 'دواء القلب، دواء السكر');
    });

    test(
      'a fired ring is never cancelled; its row goes after the retention',
      () async {
        final repository = build();
        await repository.reschedule();
        now = t8.add(const Duration(minutes: 1));
        await repository.reschedule();
        final cancels = engine.calls.where((c) => c.startsWith('cancel'));
        expect(cancels, isEmpty);
        expect(
          (await rows()).where((r) => r.fireAt == t8),
          hasLength(1),
          reason: 'kept for the alarm screen',
        );

        now = t8.add(AlarmRepositoryImpl.firedRetention);
        await repository.reschedule();
        expect((await rows()).where((r) => r.fireAt == t8), isEmpty);
        expect(engine.calls.where((c) => c.startsWith('cancel')), isEmpty);
      },
    );

    test('one failing schedule is logged and skipped; the next reschedule retries it', () async {
      final repository = build();
      engine.failScheduleFor = {(await _firstRingId(repository, engine))};
      await local.deleteAllRings();
      engine.scheduled.clear();
      await repository.reschedule();
      expect(engine.scheduled, hasLength(7));
      engine.failScheduleFor = {};
      await repository.reschedule();
      expect(engine.scheduled, hasLength(8));
    });

    test(
      'notification engine: 80 rings in the window → the 60 earliest',
      () async {
        final capped = FakeAlarmEngine(capacity: 60);
        snapshot = Ok(
          alarmSnapshot([
            alarmMedicine(
              'm1',
              times: [
                for (var h = 0; h < 20; h++)
                  '${h.toString().padLeft(2, '0')}:30',
              ],
            ),
          ]),
        );
        now = DateTime.utc(2026, 12, 6, 20);
        final repository = build(with_: capped);
        await repository.reschedule();
        final scheduled = capped.scheduled.values.toList()
          ..sort((a, b) => a.fireAt.compareTo(b.fireAt));
        expect(scheduled, hasLength(60));
        final latest = scheduled.last.fireAt;
        final all = (await rows());
        expect(all, hasLength(60));
        expect(all.every((r) => !r.fireAt.isAfter(latest)), isTrue);
      },
    );

    test(
      'purges confirmations past keep_until: yesterday kept, two days ago gone',
      () async {
        final repository = build();
        await local.saveConfirmations([
          (
            medicineId: 'm1',
            scheduledAt: t8.subtract(const Duration(days: 1)),
            takenAt: t8,
            keepUntil: DateTime.utc(2026, 12, 7, 21),
          ),
          (
            medicineId: 'm1',
            scheduledAt: t8.subtract(const Duration(days: 2)),
            takenAt: t8,
            keepUntil: DateTime.utc(2026, 12, 6, 21),
          ),
        ]);
        await repository.reschedule();
        expect(await local.confirmedKeys(), {'m1|2026-12-06T05:00:00Z'});
      },
    );

    test('no paired id, or a copy of another profile, arms nothing and cancels every ring', () async {
      final repository = build();
      await repository.reschedule();
      expect(engine.scheduled, hasLength(8));

      paired = null;
      expect((await repository.reschedule()).isSuccess, isTrue);
      expect(engine.scheduled, isEmpty);
      expect(engine.calls.last, 'cancelAll');
      expect(await rows(), isEmpty);

      paired = 'OTHER';
      await repository.reschedule();
      expect(engine.scheduled, isEmpty);
      expect(await rows(), isEmpty);
    });

    test(
      'a ring whose row cannot be saved is cancelled at once (no orphan)',
      () async {
        local.failSaveRing = true;
        final repository = build();
        expect((await repository.reschedule()).isSuccess, isTrue);
        expect(engine.scheduled, isEmpty);
        expect(
          engine.calls.where((c) => c.startsWith('cancel:')),
          hasLength(8),
        );

        local.failSaveRing = false;
        await repository.reschedule();
        expect(engine.scheduled, hasLength(8));
        expect(await rows(), hasLength(8));
      },
    );
  });

  group('confirm', () {
    test('stores every dose at the tap time, stops the sound, cancels ring 2, and later reschedules skip the slot', () async {
      final repository = build();
      await repository.reschedule();
      now = t8.add(const Duration(minutes: 2));
      final ring1 = (await rows()).firstWhere((r) => r.fireAt == t8);
      final slot = (await repository.slotForRing(ring1.platformId)).dataOrNull!;
      expect(slot.medicines.map((m) => m.id), ['m1', 'm2']);

      expect((await repository.confirm(slot, now)).isSuccess, isTrue);

      final db = await database.database;
      final confirmations = await db.query(
        'local_confirmations',
        orderBy: 'medicine_id',
      );
      expect(
        confirmations.map(
          (r) => (
            r['medicine_id'],
            r['scheduled_at'],
            r['taken_at'],
            r['keep_until'],
          ),
        ),
        [
          (
            'm1',
            '2026-12-07T05:00:00Z',
            '2026-12-07T05:02:00Z',
            '2026-12-08T21:00:00Z',
          ),
          (
            'm2',
            '2026-12-07T05:00:00Z',
            '2026-12-07T05:02:00Z',
            '2026-12-08T21:00:00Z',
          ),
        ],
      );
      final outbox = await db.query('dose_outbox', orderBy: 'medicine_id');
      expect(
        outbox.map((r) => (r['medicine_id'], r['scheduled_at'], r['taken_at'])),
        [
          ('m1', '2026-12-07T05:00:00Z', '2026-12-07T05:02:00Z'),
          ('m2', '2026-12-07T05:00:00Z', '2026-12-07T05:02:00Z'),
        ],
      );
      expect(engine.calls, contains('stop:${ring1.platformId}'));
      final ring2 = engine.scheduled.values.where(
        (r) => r.fireAt == t8.add(const Duration(minutes: 15)),
      );
      expect(ring2, isEmpty);
      expect(
        (await rows()).where(
          (r) => r.scheduledAt == t8 && r.fireAt.isAfter(now),
        ),
        isEmpty,
      );

      await repository.reschedule();
      expect(
        engine.scheduled.values.where(
          (r) => r.fireAt == t8.add(const Duration(minutes: 15)),
        ),
        isEmpty,
      );
      expect(
        engine.scheduled.values.where((r) => r.fireAt == t20),
        hasLength(1),
      );
    });

    test(
      'a failed write answers the failure; ring 2 is cancelled anyway',
      () async {
        final repository = build();
        await repository.reschedule();
        now = t8.add(const Duration(minutes: 2));
        final ring1 = (await rows()).firstWhere((r) => r.fireAt == t8);
        final slot = (await repository.slotForRing(ring1.platformId))
            .dataOrNull!;
        local.failConfirmations = true;

        expect((await repository.confirm(slot, now)).isFailure, isTrue);
        expect(
          engine.scheduled.values.where(
            (r) => r.fireAt == t8.add(const Duration(minutes: 15)),
          ),
          isEmpty,
        );
      },
    );
  });

  group('late tap confirm', () {
    test('a silent slot stops only its fired ring 1; it stores, writes the outbox and still cancels ring 2', () async {
      final repository = build();
      await repository.reschedule();
      now = DateTime.utc(2026, 12, 7, 5, 10);
      final dosesBefore = (await repository.doses()).dataOrNull!;
      final late = dosesBefore.today.firstWhere(
        (s) => s.slot.scheduledAt == t8,
      );
      expect(late.past, isTrue);
      final ring1 = (await rows()).firstWhere((r) => r.fireAt == t8);
      engine.calls.clear();

      final slot = AlarmSlot.late(
        slot: late.slot,
        photoPaths: dosesBefore.photoPaths,
      );
      expect((await repository.confirm(slot, now)).isSuccess, isTrue);

      expect(engine.calls.where((c) => c.startsWith('stop:')), [
        'stop:${ring1.platformId}',
      ]);
      expect(
        engine.scheduled.values.where(
          (r) => r.fireAt == t8.add(const Duration(minutes: 15)),
        ),
        isEmpty,
      );
      final db = await database.database;
      final outbox = await db.query('dose_outbox', orderBy: 'medicine_id');
      expect(
        outbox.map((r) => (r['medicine_id'], r['scheduled_at'], r['taken_at'])),
        [
          ('m1', '2026-12-07T05:00:00Z', '2026-12-07T05:10:00Z'),
          ('m2', '2026-12-07T05:00:00Z', '2026-12-07T05:10:00Z'),
        ],
      );
      final after = (await repository.doses()).dataOrNull!;
      expect(after.today.where((s) => s.slot.scheduledAt == t8), isEmpty);
    });
  });

  group('late tap while a fired ring still sounds', () {
    test('late confirm stops and cancels every fired ring of the slot, not other slots', () async {
      final repository = build();
      await repository.reschedule();
      final slotRows = (await rows())
          .where((r) => r.scheduledAt == t8)
          .toList();
      expect(slotRows, hasLength(2));
      final other = (await rows()).firstWhere((r) => r.scheduledAt == t20);
      now = DateTime.utc(2026, 12, 7, 5, 20);
      final doses = (await repository.doses()).dataOrNull!;
      final late = doses.today.firstWhere((s) => s.slot.scheduledAt == t8);
      engine.calls.clear();

      expect(
        (await repository.confirm(
          AlarmSlot.late(slot: late.slot),
          now,
        )).isSuccess,
        isTrue,
      );

      for (final row in slotRows) {
        expect(
          engine.calls,
          containsAll(['stop:${row.platformId}', 'cancel:${row.platformId}']),
        );
      }
      expect(engine.calls.where((c) => c.contains(other.platformId)), isEmpty);
    });
  });

  group('doses', () {
    test('next slot with the local photo paths, today\'s other open slots, refresh at the next slot', () async {
      snapshot = Ok(
        snapshot.dataOrNull!.withPhotoPaths({'ph1': '/support/photos/ph1.jpg'}),
      );
      final doses = (await build().doses()).dataOrNull!;

      expect(doses.next!.slot.scheduledAt, t8);
      expect((doses.next!.hour, doses.next!.minute), (8, 0));
      expect(doses.next!.slot.medicines.map((m) => m.id), ['m1', 'm2']);
      expect(doses.nextIsLaterDay, isFalse);
      expect(doses.photoPathOf(doses.next!.slot), '/support/photos/ph1.jpg');
      expect(doses.today.map((s) => (s.slot.scheduledAt, s.past)), [
        (t20, false),
      ]);
      expect(doses.refreshAt, t8);
    });

    test('confirmed slots leave; partly confirmed slots stay', () async {
      final repository = build();
      await local.saveConfirmations([
        (
          medicineId: 'm1',
          scheduledAt: t8,
          takenAt: start,
          keepUntil: DateTime.utc(2026, 12, 9),
        ),
      ]);
      expect((await repository.doses()).dataOrNull!.next!.slot.scheduledAt, t8);

      await local.saveConfirmations([
        (
          medicineId: 'm2',
          scheduledAt: t8,
          takenAt: start,
          keepUntil: DateTime.utc(2026, 12, 9),
        ),
      ]);
      final doses = (await repository.doses()).dataOrNull!;
      expect(doses.next!.slot.scheduledAt, t20);
      expect(doses.today, isEmpty);
    });

    test(
      'no copy, an empty copy, or a copy of another profile: empty',
      () async {
        snapshot = const Ok(null);
        expect((await build().doses()).dataOrNull, ParentDoses.empty);

        snapshot = Ok(alarmSnapshot(const []));
        final empty = (await build().doses()).dataOrNull!;
        expect(empty.next, isNull);
        expect(empty.today, isEmpty);

        snapshot = Ok(alarmSnapshot([alarmMedicine('m1')]));
        paired = '01JOTHER';
        expect((await build().doses()).dataOrNull, ParentDoses.empty);
      },
    );

    test(
      'an unreadable copy answers the failure and touches no ring',
      () async {
        snapshot = const Err(CacheFailure());
        expect((await build().doses()).isFailure, isTrue);
        expect(engine.calls, isEmpty);
      },
    );

    test('never waits behind the chain and never calls the engine', () async {
      final repository = build();
      final doses = await repository.doses();
      expect(doses.isSuccess, isTrue);
      expect(engine.calls, isEmpty);
      expect(engine.initializations, 0);
      expect(SlotPlanner.window, const Duration(hours: 48));
    });
  });

  group('watchConfirmations', () {
    test(
      'emits after a confirm write and after a clear; not after a failed write',
      () async {
        final repository = build();
        await repository.reschedule();
        now = t8.add(const Duration(minutes: 2));
        final ring1 = (await rows()).firstWhere((r) => r.fireAt == t8);
        final slot = (await repository.slotForRing(ring1.platformId))
            .dataOrNull!;
        var events = 0;
        final subscription = repository.watchConfirmations().listen(
          (_) => events++,
        );
        addTearDown(subscription.cancel);

        await repository.confirm(slot, now);
        await Future<void>.delayed(Duration.zero);
        expect(events, 1);

        await repository.clearConfirmations();
        await Future<void>.delayed(Duration.zero);
        expect(events, 2);

        local.failConfirmations = true;
        await repository.confirm(slot, now);
        await Future<void>.delayed(Duration.zero);
        expect(events, 2);
      },
    );
  });

  group('clearConfirmations', () {
    test('empties the local confirmations and the outbox', () async {
      final repository = build();
      await repository.reschedule();
      now = t8.add(const Duration(minutes: 2));
      final ring1 = (await rows()).firstWhere((r) => r.fireAt == t8);
      final slot = (await repository.slotForRing(ring1.platformId)).dataOrNull!;
      await repository.confirm(slot, now);
      final db = await database.database;
      expect(await db.query('dose_outbox'), hasLength(2));

      expect((await repository.clearConfirmations()).isSuccess, isTrue);
      expect(await db.query('dose_outbox'), isEmpty);
      expect(await db.query('local_confirmations'), isEmpty);
    });

    test('a failed clear answers the failure', () async {
      local.failClear = true;
      expect((await build().clearConfirmations()).isFailure, isTrue);
    });
  });

  group('slotForRing', () {
    test(
      'a known ring answers its slot with ring number and local photo paths',
      () async {
        snapshot = Ok(
          (snapshot.dataOrNull!).withPhotoPaths(const {
            'ph1': '/photos/ph1.jpg',
          }),
        );
        final repository = build();
        await repository.reschedule();
        final ring2 = (await rows()).firstWhere(
          (r) => r.fireAt == t8.add(const Duration(minutes: 15)),
        );

        final slot = (await repository.slotForRing(ring2.platformId))
            .dataOrNull!;
        expect(slot.ring, 2);
        expect(slot.platformId, ring2.platformId);
        expect(slot.slot.scheduledAt, t8);
        expect(slot.photoPathOf(slot.medicines.first), '/photos/ph1.jpg');
        expect(slot.photoPathOf(slot.medicines.last), isNull);
      },
    );

    test(
      'an unknown platform id or a slot without local medicine answers null',
      () async {
        final repository = build();
        await repository.reschedule();
        expect((await repository.slotForRing('unknown')).dataOrNull, isNull);

        final ring20 = (await rows()).firstWhere((r) => r.fireAt == t20);
        snapshot = Ok(
          alarmSnapshot([
            alarmMedicine('m2', start: const CalendarDate(2026, 12, 1)),
          ]),
        );
        final result = await repository.slotForRing(ring20.platformId);
        expect(result.isSuccess, isTrue);
        expect(result.dataOrNull, isNull);
      },
    );
  });

  group('cancelAll', () {
    test('cancels every ring and clears the table', () async {
      final repository = build();
      await repository.reschedule();
      expect((await repository.cancelAll()).isSuccess, isTrue);
      expect(engine.scheduled, isEmpty);
      expect(await rows(), isEmpty);
    });

    test(
      'an engine failure still clears the table and answers the failure',
      () async {
        final repository = build();
        await repository.reschedule();
        engine.failCancelAll = true;
        expect((await repository.cancelAll()).isFailure, isTrue);
        expect(await rows(), isEmpty);
      },
    );
  });

  test('stopRing, watchRings and activeRing go to the engine', () async {
    final repository = build();
    engine.activeId = 'p1';
    expect((await repository.activeRing()).dataOrNull, 'p1');
    await repository.stopRing('p1');
    expect(engine.calls, contains('stop:p1'));
    final fired = <String>[];
    final sub = repository.watchRings().listen(fired.add);
    engine.firedController.add('p2');
    await pumpEventQueue();
    expect(fired, ['p2']);
    await sub.cancel();
  });
}

Future<int> _firstRingId(
  AlarmRepositoryImpl repository,
  FakeAlarmEngine engine,
) async {
  await repository.reschedule();
  final first = engine.scheduled.values.toList()
    ..sort((a, b) => a.fireAt.compareTo(b.fireAt));
  return first.first.ringId;
}
