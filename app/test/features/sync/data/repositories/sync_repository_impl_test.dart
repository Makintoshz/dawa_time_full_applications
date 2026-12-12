import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/storage/app_database.dart';
import 'package:app/src/core/storage/photo_file_store.dart';
import 'package:app/src/features/sync/data/datasources/sync_local_datasource.dart';
import 'package:app/src/features/sync/data/datasources/sync_remote_datasource.dart';
import 'package:app/src/features/sync/data/repositories/sync_repository_impl.dart';
import 'package:app/src/features/sync/domain/entities/parent_snapshot.dart';
import 'package:app/src/features/medicines/domain/entities/food_relation.dart';
import 'package:app/src/features/medicines/domain/entities/medicine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';
import '../../../../helpers/test_database.dart';

ParentSnapshot at(int version) => ParentSnapshot(
  profileId: tSnapshot5.profileId,
  displayName: tSnapshot5.displayName,
  timezone: tSnapshot5.timezone,
  version: version,
  medicines: version.isEven ? [tMedicine] : [tMedicine, tMedicine2],
);

class FakeSyncServer implements SyncRemoteDataSource {
  int version = 5;
  final List<int> acks = [];
  final List<String?> zones = [];
  int fetches = 0;

  @override
  Future<ParentSnapshot> fetchSnapshot({String? timezone}) async {
    fetches++;
    zones.add(timezone);
    final answer = at(version);
    await Future<void>.delayed(Duration.zero);
    return answer;
  }

  @override
  Future<void> acknowledge(int version) async {
    if (version > this.version) throw const ValidationException();
    acks.add(version);
  }

  @override
  Future<Uint8List> downloadPhoto(String medicineId) async =>
      throw const NotFoundException();
}

void main() {
  late MockSyncRemoteDataSource remote;
  late MockDeviceInfoDataSource info;
  late AppDatabase database;
  late SyncLocalDataSourceImpl local;
  late FakePhotoFileStore photos;
  String? pairedId;
  Future<String?> paired() async => pairedId;

  setUp(() {
    pairedId = tSnapshot5.profileId;
    remote = MockSyncRemoteDataSource();
    info = MockDeviceInfoDataSource();
    when(() => info.read()).thenAnswer((_) async => tDeviceInfo);
    database = inMemoryAppDatabase();
    local = SyncLocalDataSourceImpl(database);
    photos = FakePhotoFileStore();
  });

  tearDown(() => database.close());

  SyncRepositoryImpl build({SyncRemoteDataSource? server}) =>
      SyncRepositoryImpl(
        remote: server ?? remote,
        local: local,
        info: info,
        photos: photos,
        pairedProfileId: paired,
      );

  group('alarm reschedule hook', () {
    test('store → reschedule (sees the new copy) → ack → photos', () async {
      final order = <String>[];
      when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
          .thenAnswer((_) async => tSnapshot5);
      when(() => remote.acknowledge(any()))
          .thenAnswer((_) async => order.add('ack'));
      final repository = SyncRepositoryImpl(
        remote: remote,
        local: local,
        info: info,
        photos: photos,
        pairedProfileId: paired,
        onStored: () async {
          order.add('reschedule v${(await local.readVersions())!.version}');
        },
      );

      await repository.sync();

      expect(order, ['reschedule v5', 'ack']);
    });

    test(
      'a throwing reschedule is logged; the sync answers Ok and still acks',
      () async {
        when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
            .thenAnswer((_) async => tSnapshot5);
        when(() => remote.acknowledge(any())).thenAnswer((_) async {});
        final repository = SyncRepositoryImpl(
          remote: remote,
          local: local,
          info: info,
          photos: photos,
          pairedProfileId: paired,
          onStored: () async => throw StateError('engine down'),
        );

        expect((await repository.sync()).dataOrNull, tSnapshot5);
        verify(() => remote.acknowledge(5)).called(1);
      },
    );

    test(
      'nothing stored (older snapshot or another profile) → no reschedule',
      () async {
        await local.replaceUnlessOlder(at(7));
        when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
            .thenAnswer((_) async => tSnapshot5);
        when(() => remote.acknowledge(any())).thenAnswer((_) async {});
        var calls = 0;
        final repository = SyncRepositoryImpl(
          remote: remote,
          local: local,
          info: info,
          photos: photos,
          pairedProfileId: paired,
          onStored: () async => calls++,
        );

        await repository.sync();
        pairedId = 'someone-else';
        await local.clear();
        await repository.sync();

        expect(calls, 0);
      },
    );
  });

  group('sync', () {
    test(
      'local v3 → snapshot v5: replaced, reported zone, ack(5) saved',
      () async {
        await local.replaceUnlessOlder(at(3));
        await local.saveAckedVersion(3);
        when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
            .thenAnswer((_) async => tSnapshot5);
        when(() => remote.acknowledge(any())).thenAnswer((_) async {});

        final result = await build().sync();

        expect(result.dataOrNull, tSnapshot5);
        verify(() => remote.fetchSnapshot(timezone: 'Asia/Riyadh')).called(1);
        verify(() => remote.acknowledge(5)).called(1);
        expect(await local.readVersions(), (version: 5, ackedVersion: 5));
      },
    );

    test('the same snapshot again: copy unchanged and no second ack', () async {
      when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
          .thenAnswer((_) async => tSnapshot5);
      when(() => remote.acknowledge(any())).thenAnswer((_) async {});
      final repository = build();

      await repository.sync();
      await repository.sync();

      verify(() => remote.acknowledge(5)).called(1);
      expect(await local.read(), tSnapshot5);
    });

    test('a failed ack keeps the copy, answers Ok, and is retried on the next sync', () async {
      when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
          .thenAnswer((_) async => tSnapshot5);
      var calls = 0;
      when(() => remote.acknowledge(any())).thenAnswer((_) async {
        if (calls++ == 0) throw const NetworkException();
      });
      final repository = build();

      final first = await repository.sync();
      expect(first.dataOrNull, tSnapshot5);
      expect(await local.readVersions(), (version: 5, ackedVersion: null));

      await repository.sync();
      verify(() => remote.acknowledge(5)).called(2);
      expect(await local.readVersions(), (version: 5, ackedVersion: 5));
    });

    test(
      'a failed fetch keeps the local copy and answers the failure',
      () async {
        await local.replaceUnlessOlder(tSnapshot5);
        when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
            .thenThrow(const NetworkException());

        final result = await build().sync();

        expect(result.failureOrNull, isA<NetworkFailure>());
        expect(await local.read(), tSnapshot5);
        verifyNever(() => remote.acknowledge(any()));
      },
    );

    test('an unreadable zone still syncs, without the query', () async {
      when(() => info.read()).thenThrow(Exception('no zone'));
      when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
          .thenAnswer((_) async => tSnapshot5);
      when(() => remote.acknowledge(any())).thenAnswer((_) async {});

      await build().sync();

      verify(() => remote.fetchSnapshot(timezone: null)).called(1);
    });

    test('overlapping calls run one after another', () async {
      final gate = Completer<ParentSnapshot>();
      var active = 0;
      var maxActive = 0;
      when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
          .thenAnswer((_) async {
            active++;
            if (active > maxActive) maxActive = active;
            final snapshot = gate.isCompleted ? tSnapshot5 : await gate.future;
            active--;
            return snapshot;
          });
      when(() => remote.acknowledge(any())).thenAnswer((_) async {});
      final repository = build();

      final first = repository.sync();
      final second = repository.sync();
      await Future<void>.delayed(Duration.zero);
      gate.complete(tSnapshot5);
      await Future.wait([first, second]);

      expect(maxActive, 1);
      verify(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
          .called(2);
      verify(() => remote.acknowledge(5)).called(1);
    });
  });

  test('readLocal maps a storage error to a failure', () async {
    final broken = MockSyncLocalDataSource();
    when(() => broken.read()).thenThrow(const CacheException());

    final result = await SyncRepositoryImpl(
      remote: remote,
      local: broken,
      info: info,
      photos: photos,
      pairedProfileId: paired,
    ).readLocal();

    expect(result, isA<Err<ParentSnapshot?>>());
    expect(result.failureOrNull, isA<CacheFailure>());
  });

  test('high-risk: two saves 1 s apart, then two concurrent syncs → later version, one row, ack = sync_version', () async {
    final server = FakeSyncServer()..version = 5;
    final repository = build(server: server);
    await repository.sync();

    server.version = 6;
    await Future<void>.delayed(const Duration(seconds: 1));
    server.version = 7;

    await Future.wait([repository.sync(), repository.sync()]);

    final db = await database.database;
    expect(await db.query('sync_state'), hasLength(1));
    expect((await local.read())!.version, 7);
    expect((await local.read())!.medicines, at(7).medicines);
    expect(server.acks.last, server.version);
    expect(await local.readVersions(), (version: 7, ackedVersion: 7));
    expect(server.zones.toSet(), {'Asia/Riyadh'});
  });

  group('photos', () {
    const photoX = '01jphoto00000000000000000x';
    const photoY = '01jphoto00000000000000000y';
    const photoZ = '01jphoto00000000000000000z';
    const medicineA = Medicine(
      id: '01JMEDICINEA',
      profileId: '01JPROFILEA',
      name: 'a',
      dose: 'd',
      foodRelation: FoodRelation.any,
      startDate: tToday,
      doseTimes: ['08:00'],
      photoId: photoY,
    );
    const medicineB = Medicine(
      id: '01JMEDICINEB',
      profileId: '01JPROFILEA',
      name: 'b',
      dose: 'd',
      foodRelation: FoodRelation.any,
      startDate: tToday,
      doseTimes: ['09:00'],
    );
    final snapshot = ParentSnapshot(
      profileId: tSnapshot5.profileId,
      displayName: tSnapshot5.displayName,
      timezone: tSnapshot5.timezone,
      version: 6,
      medicines: const [medicineA, medicineB],
    );
    final bytesY = Uint8List.fromList([0xFF, 0xD8, 0x59]);

    setUp(() {
      when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
          .thenAnswer((_) async => snapshot);
      when(() => remote.acknowledge(any())).thenAnswer((_) async {});
    });

    test('downloads the new photo, deletes the dropped ones, and answers the local paths', () async {
      photos.files[photoX] = Uint8List(1);
      photos.files[photoZ] = Uint8List(1);
      when(() => remote.downloadPhoto(medicineA.id))
          .thenAnswer((_) async => bytesY);

      final result = await build().sync();

      expect(photos.files.keys, [photoY]);
      expect(photos.files[photoY], bytesY);
      verify(() => remote.downloadPhoto(medicineA.id)).called(1);
      verifyNever(() => remote.downloadPhoto(medicineB.id));
      final stored = result.dataOrNull!;
      expect(stored.medicines, snapshot.medicines);
      expect(stored.photoPaths, {photoY: '/photos/$photoY.jpg'});
    });

    test('a photo already on the device is not downloaded again', () async {
      photos.files[photoY] = bytesY;

      await build().sync();

      verifyNever(() => remote.downloadPhoto(any()));
      expect(photos.files.keys, [photoY]);
    });

    test('a failed download keeps the copy and the ack, shows no path, and the next sync downloads it', () async {
      var calls = 0;
      when(() => remote.downloadPhoto(medicineA.id)).thenAnswer((_) async {
        if (calls++ == 0) throw const NetworkException();
        return bytesY;
      });
      final repository = build();

      final first = await repository.sync();

      expect(first.isSuccess, isTrue);
      expect(first.dataOrNull!.medicines, snapshot.medicines);
      expect(first.dataOrNull!.photoPaths, isEmpty);
      verify(() => remote.acknowledge(6)).called(1);
      expect(await local.readVersions(), (version: 6, ackedVersion: 6));

      final second = await repository.sync();

      expect(second.dataOrNull!.photoPaths, {photoY: '/photos/$photoY.jpg'});
      verifyNever(() => remote.acknowledge(any()));
    });

    test('the ack is sent before any download starts', () async {
      final order = <String>[];
      when(() => remote.acknowledge(any()))
          .thenAnswer((_) async => order.add('ack'));
      when(() => remote.downloadPhoto(any())).thenAnswer((_) async {
        order.add('download');
        return bytesY;
      });

      await build().sync();

      expect(order, ['ack', 'download']);
    });

    test('a broken file store never fails the sync', () async {
      final broken = _ThrowingPhotoStore();
      final result = await SyncRepositoryImpl(
        remote: remote,
        local: local,
        info: info,
        photos: broken,
        pairedProfileId: paired,
      ).sync();

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull!.photoPaths, isEmpty);
      expect(await local.readVersions(), (version: 6, ackedVersion: 6));
    });

    test('high-risk: a v1 database with a stored copy opens under v2 unchanged; the next sync fills the photo', () async {
      final dir = await Directory.systemTemp.createTemp('dawa_v1_');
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
      await v1.insert('sync_state', {
        'id': 1,
        'profile_id': tSnapshot5.profileId,
        'display_name': tSnapshot5.displayName,
        'timezone': tSnapshot5.timezone,
        'version': 5,
        'acked_version': 5,
      });
      await v1.insert('local_medicines', {
        'id': medicineA.id,
        'name': medicineA.name,
        'dose': medicineA.dose,
        'food_relation': 'any',
        'start_date': '2026-12-06',
        'end_date': null,
        'position': 0,
      });
      await v1.insert('local_dose_times', {
        'medicine_id': medicineA.id,
        'time': '08:00',
      });
      await v1.close();

      final upgraded = AppDatabase(factory: factory, path: () async => path);
      addTearDown(upgraded.close);
      final upgradedLocal = SyncLocalDataSourceImpl(upgraded);

      final before = await upgradedLocal.read();
      expect(before!.version, 5);
      expect(before.medicines.single.id, medicineA.id);
      expect(before.medicines.single.doseTimes, ['08:00']);
      expect(before.medicines.single.photoId, isNull);
      expect(await upgradedLocal.readVersions(), (version: 5, ackedVersion: 5));

      when(() => remote.downloadPhoto(medicineA.id))
          .thenAnswer((_) async => bytesY);
      final result = await SyncRepositoryImpl(
        remote: remote,
        local: upgradedLocal,
        info: info,
        photos: photos,
        pairedProfileId: paired,
      ).sync();

      expect(result.dataOrNull!.medicines.first.photoId, photoY);
      expect(result.dataOrNull!.photoPaths, {photoY: '/photos/$photoY.jpg'});
      expect(photos.files[photoY], bytesY);
      expect(await upgradedLocal.readVersions(), (version: 6, ackedVersion: 6));
    });
  });

  group('clearLocal', () {
    test(
      'empties the copy and the photo folder on a real DB and temp directory',
      () async {
        final dir = await Directory.systemTemp.createTemp('dawa_wipe_');
        addTearDown(() => dir.delete(recursive: true));
        final files = LocalPhotoFileStore(baseDirectory: () async => dir);
        await files.write(
          '01jphoto0000000000000000aa',
          Uint8List.fromList([1]),
        );
        await files.write(
          '01jphoto0000000000000000bb',
          Uint8List.fromList([2]),
        );
        await local.replaceUnlessOlder(tSnapshot5);
        final repository = SyncRepositoryImpl(
          remote: remote,
          local: local,
          info: info,
          photos: files,
          pairedProfileId: paired,
        );

        final result = await repository.clearLocal();

        expect(result.isSuccess, isTrue);
        final db = await database.database;
        expect(await db.query('sync_state'), isEmpty);
        expect(await db.query('local_medicines'), isEmpty);
        expect(await db.query('local_dose_times'), isEmpty);
        expect(
          await Directory(p.join(dir.path, LocalPhotoFileStore.folder))
              .list()
              .toList(),
          isEmpty,
        );
      },
    );

    test(
      'waits for a sync in flight, so the sync cannot write after the wipe',
      () async {
        final gate = Completer<ParentSnapshot>();
        when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
            .thenAnswer((_) => gate.future);
        when(() => remote.acknowledge(any())).thenAnswer((_) async {});
        final repository = build();

        final sync = repository.sync();
        final clear = repository.clearLocal();
        await Future<void>.delayed(Duration.zero);
        gate.complete(tSnapshot5);
        await sync;
        expect((await clear).isSuccess, isTrue);

        expect(await local.read(), isNull);
      },
    );

    test('race with another isolate: a sync fetched with the old token stores nothing after the wipe', () async {
      final gate = Completer<ParentSnapshot>();
      when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
          .thenAnswer((_) => gate.future);
      when(() => remote.acknowledge(any())).thenAnswer((_) async {});
      await local.replaceUnlessOlder(at(3));
      final background = build();
      final foreground = build();

      final sync = background.sync();
      await Future<void>.delayed(Duration.zero);
      pairedId = null;
      expect((await foreground.clearLocal()).isSuccess, isTrue);
      gate.complete(tSnapshot5);
      final result = await sync;

      expect(result.dataOrNull, isNull);
      expect(await local.read(), isNull);
      verifyNever(() => remote.acknowledge(any()));
    });

    test(
      'a snapshot for another profile than the paired one is not stored',
      () async {
        when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
            .thenAnswer((_) async => tSnapshot5);
        pairedId = '01JOTHERPROFILE00000000000';

        await build().sync();

        expect(await local.read(), isNull);
      },
    );

    test('an unreadable paired id stores nothing', () async {
      when(() => remote.fetchSnapshot(timezone: any(named: 'timezone')))
          .thenAnswer((_) async => tSnapshot5);
      final repository = SyncRepositoryImpl(
        remote: remote,
        local: local,
        info: info,
        photos: photos,
        pairedProfileId: () async => throw const CacheException(),
      );

      await repository.sync();

      expect(await local.read(), isNull);
    });

    test('a storage error answers a failure', () async {
      final broken = MockSyncLocalDataSource();
      when(() => broken.clear()).thenThrow(const CacheException());

      final result = await SyncRepositoryImpl(
        remote: remote,
        local: broken,
        info: info,
        photos: photos,
        pairedProfileId: paired,
      ).clearLocal();

      expect(result.failureOrNull, isA<CacheFailure>());
    });
  });
}

class _ThrowingPhotoStore implements PhotoFileStore {
  @override
  Future<String?> pathFor(String photoId) async =>
      throw const FileSystemException('no disk');

  @override
  Future<void> write(String photoId, Uint8List bytes) async =>
      throw const FileSystemException('no disk');

  @override
  Future<void> deleteAllExcept(Set<String> keep) async =>
      throw const FileSystemException('no disk');
}
