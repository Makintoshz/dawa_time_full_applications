import 'dart:async';

import 'package:app/src/core/alarm/alarm_engine.dart';
import 'package:app/src/core/alarm/alarm_permission.dart';
import 'package:app/src/core/alarm/announcer.dart';
import 'package:app/src/core/alarm/haptics.dart';
import 'package:app/src/features/alarms/domain/usecases/cancel_all_alarms.dart';
import 'package:app/src/features/alarms/domain/usecases/check_alarm_permissions.dart';
import 'package:app/src/features/alarms/domain/usecases/clear_local_confirmations.dart';
import 'package:app/src/features/alarms/domain/usecases/confirm_slot.dart';
import 'package:app/src/features/alarms/domain/usecases/get_active_ring.dart';
import 'package:app/src/features/alarms/domain/usecases/get_ring_slot.dart';
import 'package:app/src/features/alarms/domain/usecases/request_alarm_permission.dart';
import 'package:app/src/features/alarms/domain/usecases/reschedule_alarms.dart';
import 'package:app/src/features/alarms/domain/usecases/send_pending_confirmations.dart';
import 'package:app/src/features/alarms/domain/usecases/stop_ring.dart';
import 'package:app/src/features/alarms/domain/usecases/watch_rings.dart';
import 'package:app/src/features/alarms/presentation/bloc/alarm_permission_bloc.dart';

import 'dart:ui' show FlutterView;

import 'package:flutter/widgets.dart' show TextDirection;
import 'package:mocktail/mocktail.dart';

class MockRescheduleAlarms extends Mock implements RescheduleAlarms {}

class MockCancelAllAlarms extends Mock implements CancelAllAlarms {}

class MockConfirmSlot extends Mock implements ConfirmSlot {}

class MockStopRing extends Mock implements StopRing {}

class MockGetRingSlot extends Mock implements GetRingSlot {}

class MockGetActiveRing extends Mock implements GetActiveRing {}

class MockWatchRings extends Mock implements WatchRings {}

class MockSendPendingConfirmations extends Mock
    implements SendPendingConfirmations {}

class MockClearLocalConfirmations extends Mock
    implements ClearLocalConfirmations {}

class FakeAlarmEngine implements AlarmEngine {
  FakeAlarmEngine({this.capacity});

  @override
  final int? capacity;

  final Map<String, RingRequest> scheduled = {};
  final List<String> calls = [];
  final StreamController<String> firedController =
      StreamController<String>.broadcast();
  int initializations = 0;
  String? activeId;
  Set<int> failScheduleFor = {};
  bool failCancelAll = false;
  var _next = 0;

  @override
  Future<void> initialize() async {
    initializations++;
    calls.add('initialize');
  }

  @override
  Future<String> schedule(RingRequest request) async {
    if (failScheduleFor.contains(request.ringId)) {
      throw StateError('schedule failed');
    }
    final id = 'p${_next++}-${request.ringId}';
    scheduled[id] = request;
    calls.add('schedule:${request.ringId}');
    return id;
  }

  @override
  Future<void> cancel(String platformId) async {
    scheduled.remove(platformId);
    calls.add('cancel:$platformId');
  }

  @override
  Future<void> cancelAll() async {
    calls.add('cancelAll');
    if (failCancelAll) throw StateError('cancel failed');
    scheduled.clear();
  }

  @override
  Future<void> stopSound(String platformId) async =>
      calls.add('stop:$platformId');

  @override
  Stream<String> get fired => firedController.stream;

  @override
  Future<String?> active() async => activeId;

  Set<int> get ringIds => {for (final r in scheduled.values) r.ringId};
}

class FakeAlarmPermissionService implements AlarmPermissionService {
  FakeAlarmPermissionService([List<AlarmPermission>? missing])
    : missingNow = missing ?? [];

  List<AlarmPermission> missingNow;
  final List<AlarmPermission> requested = [];

  bool grantOnRequest = false;

  @override
  Future<List<AlarmPermission>> missing() async => List.of(missingNow);

  @override
  Future<void> request(AlarmPermission permission) async {
    requested.add(permission);
    if (grantOnRequest) missingNow.remove(permission);
  }
}

AlarmPermissionBloc permissionBlocFor([FakeAlarmPermissionService? service]) {
  final fake = service ?? FakeAlarmPermissionService();
  return AlarmPermissionBloc(
    check: CheckAlarmPermissions(fake),
    request: RequestAlarmPermission(fake),
  );
}

class FakeHaptics implements Haptics {
  int successes = 0;

  @override
  Future<void> success() async => successes++;
}

class FakeAnnouncer implements Announcer {
  final List<(String, TextDirection)> messages = [];

  @override
  Future<void> announce(
    FlutterView view,
    String message,
    TextDirection direction,
  ) async => messages.add((message, direction));
}
