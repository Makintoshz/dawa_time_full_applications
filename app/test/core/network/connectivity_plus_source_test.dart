import 'dart:async';

import 'package:app/src/core/network/connectivity_plus_source.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('online = any result other than none', () {
    expect(
      ConnectivityPlusSource.isOnlineResult([ConnectivityResult.wifi]),
      isTrue,
    );
    expect(
      ConnectivityPlusSource.isOnlineResult([
        ConnectivityResult.none,
        ConnectivityResult.mobile,
      ]),
      isTrue,
    );
    expect(
      ConnectivityPlusSource.isOnlineResult([ConnectivityResult.none]),
      isFalse,
    );
    expect(ConnectivityPlusSource.isOnlineResult(const []), isFalse);
  });

  test('isOnline maps the check; a plugin error answers online', () async {
    expect(
      await ConnectivityPlusSource(check: () async => [ConnectivityResult.none])
          .isOnline(),
      isFalse,
    );
    expect(
      await ConnectivityPlusSource(
        check: () async => [ConnectivityResult.mobile],
      ).isOnline(),
      isTrue,
    );
    expect(
      await ConnectivityPlusSource(
        check: () async => throw StateError('no plugin'),
      ).isOnline(),
      isTrue,
    );
  });

  test('watch gives the current value, then changes, without consecutive duplicates', () async {
    final changes = StreamController<List<ConnectivityResult>>();
    final source = ConnectivityPlusSource(
      check: () async => [ConnectivityResult.wifi],
      changes: () => changes.stream,
    );
    final values = <bool>[];
    final sub = source.watch().listen(values.add);
    await Future<void>.delayed(Duration.zero);

    changes
      ..add([ConnectivityResult.mobile])
      ..add([ConnectivityResult.none])
      ..add([ConnectivityResult.none])
      ..add([ConnectivityResult.wifi]);
    await Future<void>.delayed(Duration.zero);

    expect(values, [true, false, true]);
    await sub.cancel();
    await changes.close();
  });

  test(
    'a failing change stream keeps the first value and never errors',
    () async {
      final source = ConnectivityPlusSource(
        check: () async => [ConnectivityResult.none],
        changes: () => Stream.error(StateError('no plugin')),
      );
      final values = <bool>[];
      final errors = <Object>[];
      await source
          .watch()
          .listen(values.add, onError: errors.add)
          .asFuture<void>();

      expect(values, [false]);
      expect(errors, isEmpty);
    },
  );
}
