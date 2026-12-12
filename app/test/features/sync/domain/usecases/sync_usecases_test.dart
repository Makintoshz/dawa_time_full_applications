import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/sync/domain/entities/sync_signal.dart';
import 'package:app/src/features/sync/domain/usecases/get_local_snapshot.dart';
import 'package:app/src/features/sync/domain/usecases/handle_sync_signal.dart';
import 'package:app/src/features/sync/domain/usecases/sync_parent_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockSyncRepository repository;

  setUp(() {
    repository = MockSyncRepository();
    when(() => repository.sync()).thenAnswer((_) async => const Ok(tSnapshot5));
  });

  group('HandleSyncSignal', () {
    test('a newer signal syncs', () async {
      when(() => repository.readLocal())
          .thenAnswer((_) async => const Ok(tSnapshot5));

      await HandleSyncSignal(repository)(const SyncSignal(version: 6));

      verify(() => repository.sync()).called(1);
    });

    test('the stored version or older does not sync', () async {
      when(() => repository.readLocal())
          .thenAnswer((_) async => const Ok(tSnapshot5));

      await HandleSyncSignal(repository)(const SyncSignal(version: 5));
      await HandleSyncSignal(repository)(const SyncSignal(version: 4));

      verifyNever(() => repository.sync());
    });

    test('no local copy counts as version 0', () async {
      when(() => repository.readLocal())
          .thenAnswer((_) async => const Ok(null));

      await HandleSyncSignal(repository)(const SyncSignal(version: 1));

      verify(() => repository.sync()).called(1);
    });

    test('an unreadable copy also syncs', () async {
      when(() => repository.readLocal())
          .thenAnswer((_) async => const Err(CacheFailure()));

      await HandleSyncSignal(repository)(const SyncSignal(version: 1));

      verify(() => repository.sync()).called(1);
    });
  });

  test(
    'SyncParentSnapshot and GetLocalSnapshot delegate to the repository',
    () async {
      when(() => repository.readLocal())
          .thenAnswer((_) async => const Ok(tSnapshot5));

      expect(
        (await SyncParentSnapshot(repository)(const NoParams())).dataOrNull,
        tSnapshot5,
      );
      expect(
        (await GetLocalSnapshot(repository)(const NoParams())).dataOrNull,
        tSnapshot5,
      );
    },
  );
}
