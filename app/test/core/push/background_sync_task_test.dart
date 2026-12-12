import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/push/background_sync_task.dart';
import 'package:app/src/core/result/result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/alarm_fakes.dart';
import '../../helpers/mocks.dart';

void main() {
  late MockSyncParentSnapshot sync;
  late MockRescheduleAlarms reschedule;
  late MockSendPendingConfirmations send;
  late MockClearDeletedProfileData clearDeleted;

  setUpAll(registerFallbacks);

  setUp(() {
    sync = MockSyncParentSnapshot();
    reschedule = MockRescheduleAlarms();
    when(() => reschedule(any())).thenAnswer((_) async => const Ok(null));
    send = MockSendPendingConfirmations();
    when(() => send(any())).thenAnswer((_) async => const Ok(null));
    clearDeleted = MockClearDeletedProfileData();
    when(() => clearDeleted(any())).thenAnswer((_) async => const Ok(null));
  });

  test('configures first, then runs one sync and answers true', () async {
    final calls = <String>[];
    when(() => sync(any())).thenAnswer((_) async {
      calls.add('sync');
      return const Ok(tSnapshot5);
    });

    final answer = await runBackgroundSyncTask(
      configure: () async => calls.add('configure'),
      resolve: () => sync,
      reschedule: () => reschedule,
      sendOutbox: () => send,
      clearDeleted: () => clearDeleted,
    );

    expect(answer, isTrue);
    expect(calls, ['configure', 'sync']);
  });

  test('reschedules after the sync, whatever the sync answered', () async {
    final calls = <String>[];
    when(() => sync(any())).thenAnswer((_) async {
      calls.add('sync');
      return const Err(NetworkFailure());
    });
    when(() => reschedule(any())).thenAnswer((_) async {
      calls.add('reschedule');
      return const Ok(null);
    });

    expect(
      await runBackgroundSyncTask(
        configure: () async {},
        resolve: () => sync,
        reschedule: () => reschedule,
        sendOutbox: () => send,
        clearDeleted: () => clearDeleted,
      ),
      isTrue,
    );
    expect(calls, ['sync', 'reschedule']);

    when(() => sync(any())).thenThrow(StateError('boom'));
    when(() => reschedule(any()))
        .thenAnswer((_) async => const Err(CacheFailure()));
    expect(
      await runBackgroundSyncTask(
        configure: () async {},
        resolve: () => sync,
        reschedule: () => reschedule,
        sendOutbox: () => send,
        clearDeleted: () => clearDeleted,
      ),
      isTrue,
    );
    verify(() => reschedule(any())).called(2);
  });

  test('a failed sync still answers true', () async {
    when(() => sync(any()))
        .thenAnswer((_) async => const Err(NetworkFailure()));

    expect(
      await runBackgroundSyncTask(
        configure: () async {},
        resolve: () => sync,
        reschedule: () => reschedule,
        sendOutbox: () => send,
        clearDeleted: () => clearDeleted,
      ),
      isTrue,
    );
    verify(() => sync(any())).called(1);
  });

  test('a throwing configure or sync is logged and answers true', () async {
    expect(
      await runBackgroundSyncTask(
        configure: () async => throw StateError('no config'),
        resolve: () => sync,
        reschedule: () => reschedule,
        sendOutbox: () => send,
        clearDeleted: () => clearDeleted,
      ),
      isTrue,
    );
    verifyNever(() => sync(any()));

    when(() => sync(any())).thenThrow(StateError('boom'));
    expect(
      await runBackgroundSyncTask(
        configure: () async {},
        resolve: () => sync,
        reschedule: () => reschedule,
        sendOutbox: () => send,
        clearDeleted: () => clearDeleted,
      ),
      isTrue,
    );
  });

  test(
    'sends the outbox last, whatever sync and reschedule answered',
    () async {
      final calls = <String>[];
      when(() => sync(any())).thenAnswer((_) async {
        calls.add('sync');
        return const Err(NetworkFailure());
      });
      when(() => reschedule(any())).thenAnswer((_) async {
        calls.add('reschedule');
        return const Err(CacheFailure());
      });
      when(() => send(any())).thenAnswer((_) async {
        calls.add('send');
        return const Err(NetworkFailure());
      });

      expect(
        await runBackgroundSyncTask(
          configure: () async {},
          resolve: () => sync,
          reschedule: () => reschedule,
          sendOutbox: () => send,
          clearDeleted: () => clearDeleted,
        ),
        isTrue,
      );
      expect(calls, ['sync', 'reschedule', 'send']);

      when(() => sync(any())).thenThrow(StateError('boom'));
      when(() => reschedule(any())).thenThrow(StateError('boom'));
      when(() => send(any())).thenThrow(StateError('boom'));
      expect(
        await runBackgroundSyncTask(
          configure: () async {},
          resolve: () => sync,
          reschedule: () => reschedule,
          sendOutbox: () => send,
          clearDeleted: () => clearDeleted,
        ),
        isTrue,
      );
      verify(() => send(any())).called(2);
    },
  );

  test('a failed configure sends nothing', () async {
    await runBackgroundSyncTask(
      configure: () async => throw StateError('no config'),
      resolve: () => sync,
      reschedule: () => reschedule,
      sendOutbox: () => send,
      clearDeleted: () => clearDeleted,
    );
    verifyNever(() => send(any()));
  });

  group('profile deleted', () {
    test('a 404 wipes the deleted profile before the reschedule', () async {
      final calls = <String>[];
      when(() => sync(any())).thenAnswer((_) async {
        calls.add('sync');
        return const Err(NotFoundFailure());
      });
      when(() => clearDeleted(any())).thenAnswer((_) async {
        calls.add('clear');
        return const Ok(null);
      });
      when(() => reschedule(any())).thenAnswer((_) async {
        calls.add('reschedule');
        return const Ok(null);
      });

      final answer = await runBackgroundSyncTask(
        configure: () async {},
        resolve: () => sync,
        reschedule: () => reschedule,
        sendOutbox: () => send,
        clearDeleted: () => clearDeleted,
      );

      expect(answer, isTrue);
      expect(calls, ['sync', 'clear', 'reschedule']);
    });

    test('other failures and successes never wipe', () async {
      for (final answer in <Object>[
        const Ok(tSnapshot5),
        const Err(NetworkFailure()),
        const Err(AuthFailure()),
      ]) {
        when(() => sync(any())).thenAnswer((_) async => answer as dynamic);
        await runBackgroundSyncTask(
          configure: () async {},
          resolve: () => sync,
          reschedule: () => reschedule,
          sendOutbox: () => send,
          clearDeleted: () => clearDeleted,
        );
      }
      verifyNever(() => clearDeleted(any()));
    });
  });
}
