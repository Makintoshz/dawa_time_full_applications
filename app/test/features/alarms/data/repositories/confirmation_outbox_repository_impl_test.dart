import 'dart:async';

import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/storage/app_database.dart';
import 'package:app/src/features/alarms/data/datasources/alarm_local_datasource.dart';
import 'package:app/src/features/alarms/data/datasources/confirmation_outbox_local_datasource.dart';
import 'package:app/src/features/alarms/data/datasources/confirmation_remote_datasource.dart';
import 'package:app/src/features/alarms/data/repositories/confirmation_outbox_repository_impl.dart';
import 'package:app/src/features/alarms/domain/entities/pending_confirmation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/outbox_data.dart';
import '../../../../helpers/test_database.dart';

class _Remote implements ConfirmationRemoteDataSource {
  final List<List<PendingConfirmation>> requests = [];
  final List<Future<void> Function()> answers = [];
  int inFlight = 0;
  int maxInFlight = 0;

  @override
  Future<void> confirm(List<PendingConfirmation> confirmations) async {
    requests.add(List.of(confirmations));
    inFlight++;
    if (inFlight > maxInFlight) maxInFlight = inFlight;
    try {
      if (answers.isNotEmpty) await answers.removeAt(0)();
    } finally {
      inFlight--;
    }
  }
}

void main() {
  late AppDatabase database;
  late AlarmLocalDataSourceImpl alarms;
  late ConfirmationOutboxLocalDataSourceImpl outbox;
  late _Remote remote;
  late ConfirmationOutboxRepositoryImpl repository;

  setUp(() {
    database = inMemoryAppDatabase();
    alarms = AlarmLocalDataSourceImpl(database);
    outbox = ConfirmationOutboxLocalDataSourceImpl(database);
    remote = _Remote();
    repository = ConfirmationOutboxRepositoryImpl(
      local: outbox,
      remote: remote,
    );
  });

  tearDown(() => database.close());

  test('an empty outbox sends nothing', () async {
    expect((await repository.send()).isSuccess, isTrue);
    expect(remote.requests, isEmpty);
  });

  test('150 rows go as 100 oldest then 50, with their original taken_at, and are deleted', () async {
    final stored = confirmations(150);
    await alarms.saveConfirmations(stored.reversed.toList());

    expect((await repository.send()).isSuccess, isTrue);

    expect(remote.requests.map((r) => r.length), [100, 50]);
    final sent = [...remote.requests[0], ...remote.requests[1]];
    expect(sent.map((c) => c.takenAt), stored.map((c) => c.takenAt));
    expect(sent.map((c) => c.scheduledAt), stored.map((c) => c.scheduledAt));
    expect(await outbox.oldest(1000), isEmpty);
  });

  test(
    '200 then 500: the first 100 are deleted, the other 50 kept, Err',
    () async {
      await alarms.saveConfirmations(confirmations(150));
      remote.answers.addAll([
        () async {},
        () async => throw const ServerException(statusCode: 500),
      ]);

      final result = await repository.send();

      expect(result.failureOrNull, isA<ServerFailure>());
      final left = await outbox.oldest(1000);
      expect(left, remote.requests[1]);
      expect(left, hasLength(50));
    },
  );

  test(
    'a network error keeps every row and the next send delivers them',
    () async {
      await alarms.saveConfirmations(confirmations(2));
      remote.answers.add(() async => throw const NetworkException());

      expect((await repository.send()).failureOrNull, const NetworkFailure());
      expect(await outbox.oldest(10), hasLength(2));

      expect((await repository.send()).isSuccess, isTrue);
      expect(remote.requests, hasLength(2));
      expect(remote.requests[1], remote.requests[0]);
      expect(await outbox.oldest(10), isEmpty);
    },
  );

  test('a 422 batch is dropped and the next batch still goes', () async {
    await alarms.saveConfirmations(confirmations(150));
    remote.answers.add(() async => throw const ValidationException());

    expect((await repository.send()).isSuccess, isTrue);

    expect(remote.requests.map((r) => r.length), [100, 50]);
    expect(await outbox.oldest(1000), isEmpty);
  });

  for (final (name, error) in <(String, Exception)>[
    ('401', const UnauthorizedException()),
    ('404', const NotFoundException()),
    ('429', const RateLimitException()),
    ('500', const ServerException(statusCode: 500)),
    ('a network error', const NetworkException()),
  ]) {
    test('$name keeps the batch and stops', () async {
      await alarms.saveConfirmations(confirmations(150));
      remote.answers.add(() async => throw error);

      expect((await repository.send()).isSuccess, isFalse);

      expect(remote.requests, hasLength(1));
      expect(await outbox.oldest(1000), hasLength(150));
    });
  }

  test('two sends at once: one request in flight, the second starts after the first ends', () async {
    await alarms.saveConfirmations(confirmations(2));
    final held = Completer<void>();
    remote.answers.add(() => held.future);

    final first = repository.send();
    final second = repository.send();
    await pumpEventQueue();
    expect(remote.requests, hasLength(1));

    await alarms.saveConfirmations(confirmations(1, medicineId: 'm9'));
    held.complete();
    expect((await first).isSuccess, isTrue);
    expect((await second).isSuccess, isTrue);

    expect(remote.maxInFlight, 1);
    expect(remote.requests.map((r) => r.map((c) => c.medicineId).toList()), [
      ['m1', 'm1'],
      ['m9'],
    ]);
    expect(await outbox.oldest(10), isEmpty);
  });

  test('a failed first send does not block the queued one', () async {
    await alarms.saveConfirmations(confirmations(1));
    remote.answers.add(() async => throw const NetworkException());

    final results = await Future.wait([repository.send(), repository.send()]);
    expect(results.map((r) => r.isSuccess), [false, true]);
    expect(await outbox.oldest(10), isEmpty);
  });

  test('an unreadable outbox answers Err without a request', () async {
    final broken = ConfirmationOutboxRepositoryImpl(
      local: ConfirmationOutboxLocalDataSourceImpl(
        AppDatabase(
          factory: nonSharedFfiFactory(),
          path: () async => throw StateError('no path'),
        ),
      ),
      remote: remote,
    );
    expect((await broken.send()).failureOrNull, isA<CacheFailure>());
    expect(remote.requests, isEmpty);
  });
}
