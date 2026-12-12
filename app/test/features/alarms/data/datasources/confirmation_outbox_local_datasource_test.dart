import 'dart:io';

import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/storage/app_database.dart';
import 'package:app/src/features/alarms/data/datasources/alarm_local_datasource.dart';
import 'package:app/src/features/alarms/data/datasources/confirmation_outbox_local_datasource.dart';
import 'package:app/src/features/alarms/domain/entities/pending_confirmation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../../../helpers/outbox_data.dart';
import '../../../../helpers/test_database.dart';

void main() {
  late AppDatabase database;
  late AlarmLocalDataSourceImpl alarms;
  late ConfirmationOutboxLocalDataSourceImpl outbox;

  setUp(() {
    database = inMemoryAppDatabase();
    alarms = AlarmLocalDataSourceImpl(database);
    outbox = ConfirmationOutboxLocalDataSourceImpl(database);
  });

  tearDown(() => database.close());

  test(
    'oldest(100) answers the 100 oldest taken_at first with their stored times',
    () async {
      await alarms.saveConfirmations(confirmations(150).reversed.toList());

      final first = await outbox.oldest(100);
      expect(first, hasLength(100));
      expect(
        first.first,
        PendingConfirmation(
          medicineId: 'm1',
          scheduledAt: DateTime.utc(2026, 12, 5),
          takenAt: DateTime.utc(2026, 12, 5, 0, 2),
        ),
      );
      for (var i = 1; i < first.length; i++) {
        expect(first[i].takenAt.isAfter(first[i - 1].takenAt), isTrue);
      }
      expect(
        first.every((c) => c.takenAt.isUtc && c.scheduledAt.isUtc),
        isTrue,
      );
      expect(await outbox.oldest(200), hasLength(150));
    },
  );

  test('ties on taken_at order by medicine id', () async {
    await alarms.saveConfirmations([
      ...confirmations(1, medicineId: 'm2'),
      ...confirmations(1, medicineId: 'm1'),
    ]);
    expect((await outbox.oldest(10)).map((c) => c.medicineId), ['m1', 'm2']);
  });

  test('delete removes exactly the given keys', () async {
    await alarms.saveConfirmations(confirmations(3));
    final rows = await outbox.oldest(10);

    await outbox.delete(rows.sublist(0, 2));

    expect(await outbox.oldest(10), [rows[2]]);
    expect(await alarms.confirmedKeys(), hasLength(3));
  });

  test('rows survive closing and reopening the database file', () async {
    final dir = await Directory.systemTemp.createTemp('dawa_outbox_');
    addTearDown(() => dir.delete(recursive: true));
    final path = p.join(dir.path, AppDatabase.fileName);
    final factory = nonSharedFfiFactory();

    final first = AppDatabase(factory: factory, path: () async => path);
    await AlarmLocalDataSourceImpl(first).saveConfirmations(confirmations(2));
    await first.close();

    final second = AppDatabase(factory: factory, path: () async => path);
    addTearDown(second.close);
    final rows = await ConfirmationOutboxLocalDataSourceImpl(second).oldest(10);
    expect(rows.map((c) => c.takenAt), [
      DateTime.utc(2026, 12, 5, 0, 2),
      DateTime.utc(2026, 12, 5, 0, 32),
    ]);
  });

  test('a database failure throws CacheException', () async {
    final broken = ConfirmationOutboxLocalDataSourceImpl(
      AppDatabase(
        factory: nonSharedFfiFactory(),
        path: () async => throw StateError('no path'),
      ),
    );
    await expectLater(broken.oldest(1), throwsA(isA<CacheException>()));
    await expectLater(broken.delete(const []), throwsA(isA<CacheException>()));
  });
}
