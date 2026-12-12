import 'package:sqflite/sqflite.dart';

import '../../../../core/alarm/alarm_ring_id.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/storage/app_database.dart';
import '../../domain/entities/pending_confirmation.dart';

abstract interface class ConfirmationOutboxLocalDataSource {
  Future<List<PendingConfirmation>> oldest(int limit);

  Future<void> delete(List<PendingConfirmation> confirmations);
}

final class ConfirmationOutboxLocalDataSourceImpl
    implements ConfirmationOutboxLocalDataSource {
  const ConfirmationOutboxLocalDataSourceImpl(this._database);

  final AppDatabase _database;

  Future<T> _guard<T>(Future<T> Function(Database db) body) async {
    try {
      return await body(await _database.database);
    } catch (e) {
      throw CacheException(e.runtimeType);
    }
  }

  @override
  Future<List<PendingConfirmation>> oldest(int limit) => _guard((db) async {
    final rows = await db.query(
      'dose_outbox',
      orderBy: 'taken_at, medicine_id, scheduled_at',
      limit: limit,
    );
    return [
      for (final row in rows)
        PendingConfirmation(
          medicineId: row['medicine_id']! as String,
          scheduledAt: DateTime.parse(row['scheduled_at']! as String),
          takenAt: DateTime.parse(row['taken_at']! as String),
        ),
    ];
  });

  @override
  Future<void> delete(List<PendingConfirmation> confirmations) => _guard(
    (db) => db.transaction((txn) async {
      for (final confirmation in confirmations) {
        await txn.delete(
          'dose_outbox',
          where: 'medicine_id = ? AND scheduled_at = ?',
          whereArgs: [
            confirmation.medicineId,
            utcIso(confirmation.scheduledAt),
          ],
        );
      }
    }),
  );
}
