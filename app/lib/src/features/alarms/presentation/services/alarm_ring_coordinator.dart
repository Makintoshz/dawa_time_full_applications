import 'dart:async';

import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/entities/alarm_slot.dart';
import '../../domain/usecases/get_active_ring.dart';
import '../../domain/usecases/get_ring_slot.dart';
import '../../domain/usecases/reschedule_alarms.dart';
import '../../domain/usecases/stop_ring.dart';
import '../../domain/usecases/watch_rings.dart';

typedef AlarmOpener = Future<void> Function(AlarmSlot slot);

final class AlarmRingCoordinator {
  AlarmRingCoordinator({
    required this._watchRings,
    required this._getActive,
    required this._reschedule,
    required this._getSlot,
    required this._stopRing,
    required this._isParent,
    required this._openAlarm,
  });

  final WatchRings _watchRings;
  final GetActiveRing _getActive;
  final RescheduleAlarms _reschedule;
  final GetRingSlot _getSlot;
  final StopRing _stopRing;
  final bool Function() _isParent;
  final AlarmOpener _openAlarm;
  StreamSubscription<String>? _subscription;
  Future<void> _tail = Future<void>.value();
  String? _openId;

  String? get openRing => _openId;

  Future<void> start() {
    _subscription ??= _watchRings().listen(
      (platformId) => _enqueue(() => _handle(platformId)),
      onError: (Object e) => AppLogger.warning('ring stream failed', e),
    );
    return _enqueue(_refresh);
  }

  Future<void> resumed() => _enqueue(_refresh);

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  Future<void> _enqueue(Future<void> Function() body) {
    final run = _tail.then((_) => body()).catchError((Object e) {
      AppLogger.warning('ring handling failed', e);
    });
    _tail = run;
    return run;
  }

  Future<void> _refresh() async {
    if (!_isParent()) return;
    await _runReschedule();
    final active = await _getActive(const NoParams());
    final platformId = active.dataOrNull;
    if (platformId != null) await _handle(platformId, rescheduled: true);
  }

  Future<void> _runReschedule() async {
    final result = await _reschedule(const NoParams());
    if (result case Err(:final failure)) {
      AppLogger.warning('reschedule failed', failure);
    }
  }

  Future<void> _handle(String platformId, {bool rescheduled = false}) async {
    if (!_isParent()) return;
    if (!rescheduled) await _runReschedule();
    if (_openId == platformId) return;
    final result = await _getSlot(platformId);
    if (result case Err(:final failure)) {
      AppLogger.warning('ring slot unreadable: $platformId', failure);
      return;
    }
    final slot = result.dataOrNull;
    if (slot == null) {
      AppLogger.info('ring without a local slot stopped: $platformId');
      await _stopRing(platformId);
      return;
    }
    _openId = platformId;
    unawaited(
      Future<void>.sync(() => _openAlarm(slot))
          .catchError(
            (Object e) =>
                AppLogger.warning('alarm screen failed: $platformId', e),
          )
          .whenComplete(() {
            if (_openId == platformId) _openId = null;
          }),
    );
  }
}
