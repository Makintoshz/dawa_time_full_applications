import 'package:sqflite/sqflite.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/storage/app_database.dart';
import '../../../medicines/domain/entities/calendar_date.dart';
import '../../../medicines/domain/entities/food_relation.dart';
import '../../../medicines/domain/entities/medicine.dart';
import '../../domain/entities/parent_snapshot.dart';

typedef SyncVersions = ({int version, int? ackedVersion});

abstract interface class SyncLocalDataSource {
  Future<ParentSnapshot?> read();

  Future<SyncVersions?> readVersions();

  Future<bool> replaceUnlessOlder(
    ParentSnapshot snapshot, {
    Future<bool> Function()? accept,
  });

  Future<void> saveAckedVersion(int version);

  Future<void> clear();
}

final class SyncLocalDataSourceImpl implements SyncLocalDataSource {
  const SyncLocalDataSourceImpl(this._database);

  final AppDatabase _database;

  Future<T> _guard<T>(Future<T> Function(Database db) body) async {
    try {
      return await body(await _database.database);
    } catch (e) {
      throw CacheException(e.runtimeType);
    }
  }

  @override
  Future<ParentSnapshot?> read() => _guard((db) async {
    final states = await db.query('sync_state', where: 'id = 1');
    if (states.isEmpty) return null;
    final state = states.single;
    final medicines = await db.query(
      'local_medicines',
      orderBy: 'position, id',
    );
    final times = await db.query('local_dose_times', orderBy: 'time');
    final byMedicine = <String, List<String>>{};
    for (final row in times) {
      byMedicine
          .putIfAbsent(row['medicine_id']! as String, () => [])
          .add(row['time']! as String);
    }
    final profileId = state['profile_id']! as String;
    return ParentSnapshot(
      profileId: profileId,
      displayName: state['display_name']! as String,
      timezone: state['timezone']! as String,
      version: state['version']! as int,
      medicines: List.unmodifiable([
        for (final row in medicines)
          Medicine(
            id: row['id']! as String,
            profileId: profileId,
            name: row['name']! as String,
            dose: row['dose']! as String,
            foodRelation: FoodRelation.fromApi(row['food_relation']),
            startDate: CalendarDate.tryParse(row['start_date'])!,
            endDate: CalendarDate.tryParse(row['end_date']),
            doseTimes: List.unmodifiable(
              byMedicine[row['id']] ?? const <String>[],
            ),
            photoId: row['photo_id'] as String?,
          ),
      ]),
    );
  });

  @override
  Future<SyncVersions?> readVersions() => _guard((db) async {
    final rows = await db.query(
      'sync_state',
      columns: ['version', 'acked_version'],
      where: 'id = 1',
    );
    if (rows.isEmpty) return null;
    return (
      version: rows.single['version']! as int,
      ackedVersion: rows.single['acked_version'] as int?,
    );
  });

  @override
  Future<bool> replaceUnlessOlder(
    ParentSnapshot snapshot, {
    Future<bool> Function()? accept,
  }) => _guard(
    (db) => db.transaction((txn) async {
      if (accept != null && !await accept()) return false;
      final rows = await txn.query(
        'sync_state',
        columns: ['version', 'acked_version'],
        where: 'id = 1',
      );
      final stored = rows.isEmpty ? null : rows.single['version']! as int;
      if (stored != null && snapshot.version < stored) return false;
      final acked = rows.isEmpty ? null : rows.single['acked_version'] as int?;

      await txn.delete('local_dose_times');
      await txn.delete('local_medicines');
      await txn.delete('sync_state');
      await txn.insert('sync_state', {
        'id': 1,
        'profile_id': snapshot.profileId,
        'display_name': snapshot.displayName,
        'timezone': snapshot.timezone,
        'version': snapshot.version,
        'acked_version': acked,
      });
      final batch = txn.batch();
      for (final (index, medicine) in snapshot.medicines.indexed) {
        batch.insert('local_medicines', {
          'id': medicine.id,
          'name': medicine.name,
          'dose': medicine.dose,
          'food_relation': medicine.foodRelation.apiValue,
          'start_date': medicine.startDate.toApi(),
          'end_date': medicine.endDate?.toApi(),
          'position': index,
          'photo_id': medicine.photoId,
        });
        for (final time in medicine.doseTimes.toSet()) {
          batch.insert('local_dose_times', {
            'medicine_id': medicine.id,
            'time': time,
          });
        }
      }
      await batch.commit(noResult: true);
      return true;
    }),
  );

  @override
  Future<void> saveAckedVersion(int version) => _guard((db) async {
    await db.update('sync_state', {'acked_version': version}, where: 'id = 1');
  });

  @override
  Future<void> clear() => _guard(
    (db) => db.transaction((txn) async {
      await txn.delete('local_dose_times');
      await txn.delete('local_medicines');
      await txn.delete('sync_state');
    }),
  );
}
