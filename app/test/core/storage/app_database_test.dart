import 'package:app/src/core/storage/app_database.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/test_database.dart';

void main() {
  test(
    'opens once with schema v4 and its six tables, photo_id included',
    () async {
      final database = inMemoryAppDatabase();
      addTearDown(database.close);

      final first = await database.database;
      expect(identical(first, await database.database), isTrue);
      expect(
        (await first.rawQuery('PRAGMA user_version')).single.values.single,
        AppDatabase.schemaVersion,
      );
      final tables = await first.query(
        'sqlite_master',
        columns: ['name'],
        where: "type = 'table'",
      );
      expect(
        tables.map((row) => row['name']),
        containsAll(<String>[
          'sync_state',
          'local_medicines',
          'local_dose_times',
          'scheduled_rings',
          'local_confirmations',
          'dose_outbox',
        ]),
      );
      expect(AppDatabase.schemaVersion, 4);
      final columns = await first.rawQuery(
        'PRAGMA table_info(local_medicines)',
      );
      expect(columns.map((c) => c['name']), contains('photo_id'));
    },
  );

  test('sync_state accepts only the row with id 1', () async {
    final database = inMemoryAppDatabase();
    addTearDown(database.close);
    final db = await database.database;

    Map<String, Object?> row(int id) => {
      'id': id,
      'profile_id': 'p',
      'display_name': 'n',
      'timezone': 'Asia/Riyadh',
      'version': 1,
    };
    await db.insert('sync_state', row(1));
    expect(() => db.insert('sync_state', row(2)), throwsA(anything));
  });

  test('a failed open is retried on the next access', () async {
    var calls = 0;
    final database = AppDatabase(
      factory: nonSharedFfiFactory(),
      path: () async {
        calls++;
        if (calls == 1) throw StateError('no path yet');
        return ':memory:';
      },
    );
    addTearDown(database.close);

    await expectLater(database.database, throwsStateError);
    expect(
      (await (await database.database).rawQuery('PRAGMA user_version'))
          .single
          .values
          .single,
      AppDatabase.schemaVersion,
    );
  });

  test(
    'a v1 file upgrades to v4 and keeps every row (photo_id null)',
    () async {
      final dir = await Directory.systemTemp.createTemp('dawa_db_');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, AppDatabase.fileName);
      final factory = nonSharedFfiFactory();

      final v1 = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) => AppDatabase.createSchemaV1(db),
        ),
      );
      await v1.insert('local_medicines', {
        'id': 'm1',
        'name': 'n',
        'dose': 'd',
        'food_relation': 'any',
        'start_date': '2026-12-06',
        'position': 0,
      });
      await v1.close();

      final database = AppDatabase(factory: factory, path: () async => path);
      addTearDown(database.close);
      final db = await database.database;

      expect(
        (await db.rawQuery('PRAGMA user_version')).single.values.single,
        4,
      );
      final rows = await db.query('local_medicines');
      expect(rows.single['id'], 'm1');
      expect(rows.single['photo_id'], isNull);
    },
  );

  test(
    'a v2 file upgrades to v4 with empty ring, confirmation and outbox tables',
    () async {
      final dir = await Directory.systemTemp.createTemp('dawa_db_');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, AppDatabase.fileName);
      final factory = nonSharedFfiFactory();

      final v2 = await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, _) async {
            await AppDatabase.createSchemaV1(db);
            await AppDatabase.upgradeToV2(db);
          },
        ),
      );
      await v2.close();

      final database = AppDatabase(factory: factory, path: () async => path);
      addTearDown(database.close);
      final db = await database.database;

      expect(
        (await db.rawQuery('PRAGMA user_version')).single.values.single,
        4,
      );
      expect(await db.query('scheduled_rings'), isEmpty);
      expect(await db.query('local_confirmations'), isEmpty);
      expect(await db.query('dose_outbox'), isEmpty);
    },
  );

  test('local_confirmations keeps one row per dose key', () async {
    final database = inMemoryAppDatabase();
    addTearDown(database.close);
    final db = await database.database;

    Map<String, Object?> row(String takenAt) => {
      'medicine_id': 'm1',
      'scheduled_at': '2026-12-07T05:00:00Z',
      'taken_at': takenAt,
      'keep_until': '2026-12-08T21:00:00Z',
    };
    await db.insert('local_confirmations', row('2026-12-07T05:02:00Z'));
    await db.insert(
      'local_confirmations',
      row('2026-12-07T05:09:00Z'),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    expect(
      (await db.query('local_confirmations')).single['taken_at'],
      '2026-12-07T05:02:00Z',
    );
  });

  test('a v3 file upgrades to v4 and copies every local confirmation into the outbox', () async {
    final dir = await Directory.systemTemp.createTemp('dawa_db_');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, AppDatabase.fileName);
    final factory = nonSharedFfiFactory();

    final v3 = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (db, _) async {
          await AppDatabase.createSchemaV1(db);
          await AppDatabase.upgradeToV2(db);
          await AppDatabase.upgradeToV3(db);
        },
      ),
    );
    for (final (id, takenAt) in [
      ('m1', '2026-12-07T05:02:00Z'),
      ('m2', '2026-12-07T05:03:00Z'),
    ]) {
      await v3.insert('local_confirmations', {
        'medicine_id': id,
        'scheduled_at': '2026-12-07T05:00:00Z',
        'taken_at': takenAt,
        'keep_until': '2026-12-08T21:00:00Z',
      });
    }
    await v3.close();

    final database = AppDatabase(factory: factory, path: () async => path);
    addTearDown(database.close);
    final db = await database.database;

    expect((await db.rawQuery('PRAGMA user_version')).single.values.single, 4);
    final outbox = await db.query('dose_outbox', orderBy: 'medicine_id');
    expect(
      outbox.map((r) => (r['medicine_id'], r['scheduled_at'], r['taken_at'])),
      [
        ('m1', '2026-12-07T05:00:00Z', '2026-12-07T05:02:00Z'),
        ('m2', '2026-12-07T05:00:00Z', '2026-12-07T05:03:00Z'),
      ],
    );
    expect(await db.query('local_confirmations'), hasLength(2));
  });
}
