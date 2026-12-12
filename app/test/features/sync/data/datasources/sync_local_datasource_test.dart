import 'package:app/src/core/storage/app_database.dart';
import 'package:app/src/features/medicines/domain/entities/medicine.dart';
import 'package:app/src/features/sync/data/datasources/sync_local_datasource.dart';
import 'package:app/src/features/sync/domain/entities/parent_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/mocks.dart';
import '../../../../helpers/test_database.dart';

ParentSnapshot snapshotAt(int version, List<Medicine> medicines) =>
    ParentSnapshot(
      profileId: tSnapshot5.profileId,
      displayName: tSnapshot5.displayName,
      timezone: tSnapshot5.timezone,
      version: version,
      medicines: medicines,
    );

void main() {
  late AppDatabase database;
  late SyncLocalDataSourceImpl local;

  setUp(() {
    database = inMemoryAppDatabase();
    local = SyncLocalDataSourceImpl(database);
  });

  tearDown(() => database.close());

  test('empty before the first sync', () async {
    expect(await local.read(), isNull);
    expect(await local.readVersions(), isNull);
  });

  test(
    'stores a snapshot and reads it back in order with ascending times',
    () async {
      expect(await local.replaceUnlessOlder(tSnapshot5), isTrue);

      expect(await local.read(), tSnapshot5);
      expect(await local.readVersions(), (version: 5, ackedVersion: null));
    },
  );

  test(
    'a newer snapshot replaces the whole copy; acked_version is kept',
    () async {
      await local.replaceUnlessOlder(snapshotAt(3, [tMedicine, tMedicine2]));
      await local.saveAckedVersion(3);

      expect(
        await local.replaceUnlessOlder(snapshotAt(5, [tMedicine2])),
        isTrue,
      );

      final stored = await local.read();
      expect(stored!.version, 5);
      expect(stored.medicines, [tMedicine2]);
      expect(await local.readVersions(), (version: 5, ackedVersion: 3));
      final db = await database.database;
      expect(await db.query('local_dose_times'), [
        {'medicine_id': tMedicine2.id, 'time': '09:30'},
      ]);
      expect(await db.query('sync_state'), hasLength(1));
    },
  );

  test('an older version leaves the copy unchanged', () async {
    await local.replaceUnlessOlder(tSnapshot5);

    expect(await local.replaceUnlessOlder(snapshotAt(4, const [])), isFalse);
    expect(await local.read(), tSnapshot5);
  });

  test(
    'the same version still replaces the content; acked_version is kept',
    () async {
      await local.replaceUnlessOlder(tSnapshot5);
      await local.saveAckedVersion(5);
      final changed = ParentSnapshot(
        profileId: tSnapshot5.profileId,
        displayName: tSnapshot5.displayName,
        timezone: 'Asia/Dubai',
        version: 5,
        medicines: [tMedicine2],
      );

      expect(await local.replaceUnlessOlder(changed), isTrue);
      expect(await local.read(), changed);
      expect(await local.replaceUnlessOlder(changed), isTrue);
      expect(await local.read(), changed);
      expect(await local.readVersions(), (version: 5, ackedVersion: 5));
    },
  );

  test(
    'concurrent replaces keep one sync_state row at the highest version',
    () async {
      await Future.wait([
        local.replaceUnlessOlder(snapshotAt(6, [tMedicine])),
        local.replaceUnlessOlder(snapshotAt(7, [tMedicine2])),
        local.replaceUnlessOlder(snapshotAt(6, [tMedicine])),
      ]);

      final db = await database.database;
      expect(await db.query('sync_state'), hasLength(1));
      expect((await local.read())!.version, 7);
      expect((await local.read())!.medicines, [tMedicine2]);
    },
  );

  test('saveAckedVersion records the acknowledged version', () async {
    await local.replaceUnlessOlder(tSnapshot5);
    await local.saveAckedVersion(5);
    expect(await local.readVersions(), (version: 5, ackedVersion: 5));
  });

  test(
    'photo ids round trip; a later snapshot without a photo clears it',
    () async {
      await local.replaceUnlessOlder(
        snapshotAt(5, const [tMedicineWithPhoto, tMedicine2]),
      );

      final stored = await local.read();
      expect(stored!.medicines.map((m) => m.photoId), [tPhotoId, null]);
      expect(stored, snapshotAt(5, const [tMedicineWithPhoto, tMedicine2]));

      await local.replaceUnlessOlder(snapshotAt(6, const [tMedicine]));
      expect((await local.read())!.medicines.single.photoId, isNull);
    },
  );

  test(
    'clear empties sync_state, local_medicines and local_dose_times',
    () async {
      await local.replaceUnlessOlder(tSnapshot5);
      await local.saveAckedVersion(5);

      await local.clear();

      final db = await database.database;
      expect(await db.query('sync_state'), isEmpty);
      expect(await db.query('local_medicines'), isEmpty);
      expect(await db.query('local_dose_times'), isEmpty);
      expect(await local.read(), isNull);
      expect(
        await local.replaceUnlessOlder(snapshotAt(1, [tMedicine])),
        isTrue,
      );
    },
  );

  test('a refused accept stores nothing and keeps the stored copy', () async {
    await local.replaceUnlessOlder(snapshotAt(3, [tMedicine]));

    expect(
      await local.replaceUnlessOlder(tSnapshot5, accept: () async => false),
      isFalse,
    );
    expect((await local.readVersions())!.version, 3);
    expect(
      await local.replaceUnlessOlder(tSnapshot5, accept: () async => true),
      isTrue,
    );
    expect((await local.readVersions())!.version, 5);
  });
}
