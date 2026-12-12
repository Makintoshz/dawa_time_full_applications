import 'package:app/src/features/sync/domain/entities/sync_signal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses a sync signal with a string version (FCM data is strings)', () {
    expect(
      SyncSignal.tryParse({'type': 'sync', 'profile_id': 'p', 'v': '6'}),
      const SyncSignal(version: 6, profileId: 'p'),
    );
    expect(
      SyncSignal.tryParse({'type': 'sync', 'v': 7}),
      const SyncSignal(version: 7),
    );
  });

  test('other types or a missing / bad version are ignored', () {
    expect(
      SyncSignal.tryParse({'type': 'paired', 'profile_id': 'p', 'v': '6'}),
      isNull,
    );
    expect(SyncSignal.tryParse({'type': 'sync', 'profile_id': 'p'}), isNull);
    expect(SyncSignal.tryParse({'type': 'sync', 'v': 'abc'}), isNull);
    expect(SyncSignal.tryParse(const {}), isNull);
  });
}
