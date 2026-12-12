import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/push/background_sync_handler.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/sync/domain/entities/sync_signal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  late MockHandleSyncSignal handleSignal;
  late List<String> calls;

  setUpAll(registerFallbacks);

  setUp(() {
    handleSignal = MockHandleSyncSignal();
    calls = [];
    when(() => handleSignal(any())).thenAnswer((_) async {
      calls.add('handle');
      return const Ok(tSnapshot5);
    });
  });

  Future<void> configure() async => calls.add('configure');

  test('a sync push runs configure, then handles the signal', () async {
    await handleBackgroundSyncMessage(
      {'type': 'sync', 'profile_id': '01JPROFILEA', 'v': '6'},
      configure: configure,
      resolve: () => handleSignal,
    );

    expect(calls, ['configure', 'handle']);
    verify(
      () =>
          handleSignal(const SyncSignal(version: 6, profileId: '01JPROFILEA')),
    ).called(1);
  });

  test('other pushes do nothing', () async {
    await handleBackgroundSyncMessage(
      {'type': 'paired', 'v': '1'},
      configure: configure,
      resolve: () => handleSignal,
    );

    expect(calls, isEmpty);
  });

  test('every error is caught', () async {
    await handleBackgroundSyncMessage(
      {'type': 'sync', 'v': '6'},
      configure: () async => throw Exception('no firebase'),
      resolve: () => handleSignal,
    );
    when(() => handleSignal(any()))
        .thenAnswer((_) async => const Err(NetworkFailure()));
    await handleBackgroundSyncMessage(
      {'type': 'sync', 'v': '6'},
      configure: configure,
      resolve: () => handleSignal,
    );
    when(() => handleSignal(any())).thenThrow(StateError('boom'));
    await handleBackgroundSyncMessage(
      {'type': 'sync', 'v': '6'},
      configure: configure,
      resolve: () => handleSignal,
    );
  });
}
