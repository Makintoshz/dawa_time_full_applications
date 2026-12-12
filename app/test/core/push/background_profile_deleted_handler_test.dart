import 'package:app/src/core/push/background_sync_handler.dart';
import 'package:app/src/core/result/result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  late MockClearDeletedProfileData clear;
  late int configured;

  setUpAll(registerFallbacks);

  setUp(() {
    clear = MockClearDeletedProfileData();
    when(() => clear(any())).thenAnswer((_) async => const Ok(null));
    configured = 0;
  });

  Future<void> run(
    Map<String, dynamic> data, {
    bool parent = true,
    String? paired = '01P',
    Future<void> Function()? configure,
  }) => handleBackgroundProfileDeletedMessage(
    data,
    configure: configure ?? () async => configured++,
    isParent: () async => parent,
    pairedProfileId: () async => paired,
    clear: () => clear,
  );

  const deleted = {'type': 'profile_deleted', 'profile_id': '01P'};

  test('a parent paired to the deleted profile wipes it', () async {
    await run(deleted);
    expect(configured, 1);
    verify(() => clear(any())).called(1);
  });

  test(
    'another profile id, a follower, or an unpaired parent wipes nothing',
    () async {
      await run({'type': 'profile_deleted', 'profile_id': '01OTHER'});
      await run(deleted, parent: false);
      await run(deleted, paired: null);
      verifyNever(() => clear(any()));
    },
  );

  test('other message types are ignored without configuring', () async {
    await run({'type': 'sync', 'profile_id': '01P', 'v': '2'});
    expect(configured, 0);
    verifyNever(() => clear(any()));
  });

  test('errors are swallowed', () async {
    await run(deleted, configure: () async => throw StateError('no firebase'));
    when(() => clear(any())).thenThrow(StateError('boom'));
    await run(deleted);
  });
}
