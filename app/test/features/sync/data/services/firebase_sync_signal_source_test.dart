import 'dart:async';

import 'package:app/src/features/sync/data/services/firebase_sync_signal_source.dart';
import 'package:app/src/features/sync/domain/entities/sync_signal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('forwards only sync signals', () async {
    final messages = StreamController<Map<String, dynamic>>();
    final source = FirebaseSyncSignalSource(
      initializer: () async {},
      messages: () => messages.stream,
    );

    final received = <SyncSignal>[];
    final subscription = source.signals.listen(received.add);
    await Future<void>.delayed(Duration.zero);
    messages
      ..add({'type': 'paired', 'profile_id': 'p', 'v': '1'})
      ..add({'type': 'sync', 'profile_id': 'p', 'v': '6'})
      ..add({'type': 'sync', 'v': 'x'});
    await Future<void>.delayed(Duration.zero);

    expect(received, [const SyncSignal(version: 6, profileId: 'p')]);
    await subscription.cancel();
    await messages.close();
  });

  test('Firebase not configured → an empty stream, no error', () async {
    var listened = false;
    final source = FirebaseSyncSignalSource(
      initializer: () async => throw Exception('no firebase'),
      messages: () {
        listened = true;
        return const Stream.empty();
      },
    );

    expect(await source.signals.toList(), isEmpty);
    expect(listened, isFalse);
  });
}
