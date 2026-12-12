import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/storage/app_database.dart';
import 'package:app/src/features/alarms/data/datasources/alarm_local_datasource.dart';
import 'package:app/src/features/alarms/domain/entities/scheduled_ring.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/test_database.dart';

void main() {
  late AppDatabase database;
  late AlarmLocalDataSourceImpl local;

  setUp(() {
    database = inMemoryAppDatabase();
    local = AlarmLocalDataSourceImpl(database);
  });

  tearDown(() => database.close());

  ScheduledRing ring(
    int id, {
    String platformId = 'p',
    int minute = 0,
    String body = 'b',
  }) => ScheduledRing(
    ringId: id,
    platformId: '$platformId$id',
    profileId: 'profile',
    scheduledAt: DateTime.utc(2026, 12, 7, 5),
    ring: 1,
    fireAt: DateTime.utc(2026, 12, 7, 5, minute),
    body: body,
  );

  test('saves, replaces, reads in fire order, finds by platform id and deletes rings', () async {
    await local.saveRing(ring(2, minute: 15));
    await local.saveRing(ring(1));
    await local.saveRing(ring(1, body: 'renamed'));

    final rows = await local.readRings();
    expect(rows.map((r) => r.ringId), [1, 2]);
    expect(rows.first.body, 'renamed');
    expect(rows.first.scheduledAt, DateTime.utc(2026, 12, 7, 5));
    expect(
      (await (await database.database).query('scheduled_rings'))
          .first['scheduled_at'],
      '2026-12-07T05:00:00Z',
    );
    expect(await local.ringByPlatformId('p2'), ring(2, minute: 15));
    expect(await local.ringByPlatformId('nope'), isNull);

    await local.deleteRing(1);
    expect((await local.readRings()).map((r) => r.ringId), [2]);
    await local.deleteAllRings();
    expect(await local.readRings(), isEmpty);
  });

  test(
    'confirmations: first taken_at wins, keys, purge by keep_until',
    () async {
      final t = DateTime.utc(2026, 12, 7, 5);
      await local.saveConfirmations([
        (
          medicineId: 'm1',
          scheduledAt: t,
          takenAt: DateTime.utc(2026, 12, 7, 5, 2),
          keepUntil: DateTime.utc(2026, 12, 8, 21),
        ),
        (
          medicineId: 'm2',
          scheduledAt: t,
          takenAt: DateTime.utc(2026, 12, 7, 5, 2),
          keepUntil: DateTime.utc(2026, 12, 8, 21),
        ),
      ]);
      await local.saveConfirmations([
        (
          medicineId: 'm1',
          scheduledAt: t,
          takenAt: DateTime.utc(2026, 12, 7, 5, 9),
          keepUntil: DateTime.utc(2026, 12, 8, 21),
        ),
      ]);
      final db = await database.database;
      expect(
        (await db.query(
          'local_confirmations',
          where: "medicine_id = 'm1'",
        )).single['taken_at'],
        '2026-12-07T05:02:00Z',
      );
      expect(await local.confirmedKeys(), {
        'm1|2026-12-07T05:00:00Z',
        'm2|2026-12-07T05:00:00Z',
      });

      await local.purgeConfirmations(DateTime.utc(2026, 12, 8, 20, 59));
      expect(await local.confirmedKeys(), hasLength(2));
      await local.purgeConfirmations(DateTime.utc(2026, 12, 8, 21));
      expect(await local.confirmedKeys(), isEmpty);
    },
  );

  group('outbox rows', () {
    final t = DateTime.utc(2026, 12, 7, 5);
    LocalConfirmation confirmation(String id, int minute) => (
      medicineId: id,
      scheduledAt: t,
      takenAt: DateTime.utc(2026, 12, 7, 5, minute),
      keepUntil: DateTime.utc(2026, 12, 8, 21),
    );

    Future<List<(Object?, Object?, Object?)>> outbox() async => [
      for (final r in await (await database.database).query(
        'dose_outbox',
        orderBy: 'medicine_id',
      ))
        (r['medicine_id'], r['scheduled_at'], r['taken_at']),
    ];

    test(
      'a confirmed 2-dose slot writes 2 outbox rows with the confirmations',
      () async {
        await local.saveConfirmations([
          confirmation('m1', 2),
          confirmation('m2', 2),
        ]);

        expect(await outbox(), [
          ('m1', '2026-12-07T05:00:00Z', '2026-12-07T05:02:00Z'),
          ('m2', '2026-12-07T05:00:00Z', '2026-12-07T05:02:00Z'),
        ]);
        expect(await local.confirmedKeys(), hasLength(2));
      },
    );

    test('confirming the same slot twice adds no outbox row and keeps the first taken_at', () async {
      await local.saveConfirmations([
        confirmation('m1', 2),
        confirmation('m2', 2),
      ]);
      await local.saveConfirmations([
        confirmation('m1', 9),
        confirmation('m2', 9),
      ]);

      expect(await outbox(), [
        ('m1', '2026-12-07T05:00:00Z', '2026-12-07T05:02:00Z'),
        ('m2', '2026-12-07T05:00:00Z', '2026-12-07T05:02:00Z'),
      ]);
    });

    test('a confirmation kept after its outbox row was sent gets no new outbox row', () async {
      await local.saveConfirmations([confirmation('m1', 2)]);
      await (await database.database).delete('dose_outbox');
      await local.saveConfirmations([confirmation('m1', 9)]);

      expect(await outbox(), isEmpty);
    });

    test('purging confirmations leaves the outbox alone', () async {
      await local.saveConfirmations([confirmation('m1', 2)]);
      await local.purgeConfirmations(DateTime.utc(2026, 12, 9));

      expect(await local.confirmedKeys(), isEmpty);
      expect(await outbox(), hasLength(1));
    });

    test('clearConfirmations empties both tables', () async {
      await local.saveConfirmations([
        confirmation('m1', 2),
        confirmation('m2', 2),
      ]);
      await local.clearConfirmations();

      expect(await outbox(), isEmpty);
      expect(await local.confirmedKeys(), isEmpty);
    });
  });

  test('a database failure throws CacheException', () async {
    final broken = AlarmLocalDataSourceImpl(
      AppDatabase(
        factory: nonSharedFfiFactory(),
        path: () async => throw StateError('no path'),
      ),
    );
    await expectLater(broken.readRings(), throwsA(isA<CacheException>()));
    await expectLater(
      broken.clearConfirmations(),
      throwsA(isA<CacheException>()),
    );
  });
}
