import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../utils/logger.dart';
import 'connectivity_source.dart';

final class ConnectivityPlusSource implements ConnectivitySource {
  ConnectivityPlusSource({
    Future<List<ConnectivityResult>> Function()? check,
    Stream<List<ConnectivityResult>> Function()? changes,
  }) : _check = check ?? (() => Connectivity().checkConnectivity()),
       _changes = changes ?? (() => Connectivity().onConnectivityChanged);

  final Future<List<ConnectivityResult>> Function() _check;
  final Stream<List<ConnectivityResult>> Function() _changes;

  static bool isOnlineResult(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);

  @override
  Future<bool> isOnline() async {
    try {
      return isOnlineResult(await _check());
    } catch (e) {
      AppLogger.warning('connectivity check failed', e);
      return true;
    }
  }

  @override
  Stream<bool> watch() => _watchRaw().distinct();

  Stream<bool> _watchRaw() async* {
    yield await isOnline();
    Stream<List<ConnectivityResult>> changes;
    try {
      changes = _changes();
    } catch (e) {
      AppLogger.warning('connectivity watch failed', e);
      return;
    }
    yield* changes.map(isOnlineResult).handleError((Object e) {
      AppLogger.warning('connectivity watch failed', e);
    });
  }
}
