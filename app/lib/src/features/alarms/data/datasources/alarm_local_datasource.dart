import 'package:sqflite/sqflite.dart';

import '../../../../core/alarm/alarm_ring_id.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/storage/app_database.dart';
import '../../domain/entities/scheduled_ring.dart';

typedef LocalConfirmation = ({
  String medicineId,
  DateTime scheduledAt,
  DateTime takenAt,
  DateTime keepUntil,
});

abstract interface class AlarmLocalDataSource {
  Future<List<ScheduledRing>> readRings();

  Future<ScheduledRing?> ringByPlatformId(String platformId);

  Future<void> saveRing(ScheduledRing ring);

  Future<void> deleteRing(int ringId);

  Future<void> deleteAllRings();

  Future<Set<String>> confirmedKeys();

  Future<void> saveConfirmations(List<LocalConfirmation> confirmations);

  Future<void> clearConfirmations();

  Future<void> purgeConfirmations(DateTime now);
}

final class AlarmLocalDataSourceImpl implements AlarmLocalDataSource {
  const AlarmLocalDataSourceImpl(this._database);

  final AppDatabase _database;

  Future<T> _guard<T>(Future<T> Function(Database db) body) async {
    try {
      return await body(await _database.database);
    } catch (e) {
      throw CacheException(e.runtimeType);
    }
  }

  static ScheduledRing _ring(Map<String, Object?> row) => ScheduledRing(
    ringId: row['ring_id']! as int,
    platformId: row['platform_id']! as String,
    profileId: row['profile_id']! as String,
    scheduledAt: DateTime.parse(row['scheduled_at']! as String),
    ring: row['ring']! as int,
    fireAt: DateTime.parse(row['fire_at']! as String),
    body: row['body']! as String,
  );

  @override
  Future<List<ScheduledRing>> readRings() => _guard(
    (db) async => [
      for (final row in await db.query(
        'scheduled_rings',
        orderBy: 'fire_at, ring_id',
      ))
        _ring(row),
    ],
  );

  @override
  Future<ScheduledRing?> ringByPlatformId(String platformId) =>
      _guard((db) async {
        final rows = await db.query(
          'scheduled_rings',
          where: 'platform_id = ?',
          whereArgs: [platformId],
          limit: 1,
        );
        return rows.isEmpty ? null : _ring(rows.single);
      });

  @override
  Future<void> saveRing(ScheduledRing ring) => _guard((db) async {
    await db.insert('scheduled_rings', {
      'ring_id': ring.ringId,
      'platform_id': ring.platformId,
      'profile_id': ring.profileId,
      'scheduled_at': utcIso(ring.scheduledAt),
      'ring': ring.ring,
      'fire_at': utcIso(ring.fireAt),
      'body': ring.body,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  });

  @override
  Future<void> deleteRing(int ringId) => _guard((db) async {
    await db.delete(
      'scheduled_rings',
      where: 'ring_id = ?',
      whereArgs: [ringId],
    );
  });

  @override
  Future<void> deleteAllRings() => _guard((db) async {
    await db.delete('scheduled_rings');
  });

  @override
  Future<Set<String>> confirmedKeys() => _guard((db) async {
    final rows = await db.query(
      'local_confirmations',
      columns: ['medicine_id', 'scheduled_at'],
    );
    return {
      for (final row in rows) '${row['medicine_id']}|${row['scheduled_at']}',
    };
  });

  @override
  Future<void> saveConfirmations(List<LocalConfirmation> confirmations) =>
      _guard(
        (db) => db.transaction((txn) async {
          for (final confirmation in confirmations) {
            final medicineId = confirmation.medicineId;
            final scheduledAt = utcIso(confirmation.scheduledAt);
            final existing = await txn.query(
              'local_confirmations',
              columns: ['medicine_id'],
              where: 'medicine_id = ? AND scheduled_at = ?',
              whereArgs: [medicineId, scheduledAt],
              limit: 1,
            );
            if (existing.isNotEmpty) continue;
            final takenAt = utcIso(confirmation.takenAt);
            await txn.insert('local_confirmations', {
              'medicine_id': medicineId,
              'scheduled_at': scheduledAt,
              'taken_at': takenAt,
              'keep_until': utcIso(confirmation.keepUntil),
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
            await txn.insert('dose_outbox', {
              'medicine_id': medicineId,
              'scheduled_at': scheduledAt,
              'taken_at': takenAt,
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
        }),
      );

  @override
  Future<void> clearConfirmations() => _guard(
    (db) => db.transaction((txn) async {
      await txn.delete('dose_outbox');
      await txn.delete('local_confirmations');
    }),
  );

  @override
  Future<void> purgeConfirmations(DateTime now) => _guard((db) async {
    await db.delete(
      'local_confirmations',
      where: 'keep_until <= ?',
      whereArgs: [utcIso(now)],
    );
  });
}
