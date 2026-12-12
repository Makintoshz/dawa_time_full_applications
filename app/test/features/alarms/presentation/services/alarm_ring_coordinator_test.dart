import 'dart:async';

import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/alarms/domain/entities/alarm_slot.dart';
import 'package:app/src/features/alarms/presentation/services/alarm_ring_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/alarm_fakes.dart';
import '../../../../helpers/mocks.dart';
import '../bloc/alarm_bloc_test.dart' show tSlot;

void main() {
  late MockWatchRings watchRings;
  late MockGetActiveRing getActive;
  late MockRescheduleAlarms reschedule;
  late MockGetRingSlot getSlot;
  late MockStopRing stopRing;
  late StreamController<String> rings;
  late List<String> calls;
  late List<Completer<void>> screens;
  late bool parent;

  setUpAll(registerFallbacks);

  setUp(() {
    watchRings = MockWatchRings();
    getActive = MockGetActiveRing();
    reschedule = MockRescheduleAlarms();
    getSlot = MockGetRingSlot();
    stopRing = MockStopRing();
    rings = StreamController<String>.broadcast();
    calls = [];
    screens = [];
    parent = true;
    when(() => watchRings()).thenAnswer((_) => rings.stream);
    when(() => getActive(any())).thenAnswer((_) async {
      calls.add('active');
      return const Ok(null);
    });
    when(() => reschedule(any())).thenAnswer((_) async {
      calls.add('reschedule');
      return const Ok(null);
    });
    when(() => getSlot(any())).thenAnswer((invocation) async {
      final id = invocation.positionalArguments.single as String;
      calls.add('slot:$id');
      return Ok(
        id == 'empty'
            ? null
            : AlarmSlot(slot: tSlot.slot, ring: 1, platformId: id),
      );
    });
    when(() => stopRing(any())).thenAnswer((invocation) async {
      calls.add('stop:${invocation.positionalArguments.single}');
      return const Ok(null);
    });
  });

  tearDown(() => rings.close());

  AlarmRingCoordinator build() => AlarmRingCoordinator(
    watchRings: watchRings,
    getActive: getActive,
    reschedule: reschedule,
    getSlot: getSlot,
    stopRing: stopRing,
    isParent: () => parent,
    openAlarm: (slot) {
      calls.add('open:${slot.platformId}');
      final screen = Completer<void>();
      screens.add(screen);
      return screen.future;
    },
  );

  test('start: reschedule, then the ring in progress opens', () async {
    when(() => getActive(any())).thenAnswer((_) async {
      calls.add('active');
      return const Ok('p1');
    });
    await build().start();
    expect(calls, ['reschedule', 'active', 'slot:p1', 'open:p1']);
  });

  test(
    'a ring from the stream: reschedule → slot → open, exactly once',
    () async {
      final coordinator = build();
      await coordinator.start();
      calls.clear();

      rings
        ..add('p2')
        ..add('p2');
      await pumpEventQueue();
      expect(calls, ['reschedule', 'slot:p2', 'open:p2', 'reschedule']);
      expect(coordinator.openRing, 'p2');

      when(() => getActive(any())).thenAnswer((_) async => const Ok('p2'));
      await coordinator.resumed();
      expect(calls.where((c) => c == 'open:p2'), hasLength(1));

      screens.single.complete();
      await pumpEventQueue();
      expect(coordinator.openRing, isNull);
    },
  );

  test('an empty slot stops the ring without a screen', () async {
    await build().start();
    calls.clear();
    rings.add('empty');
    await pumpEventQueue();
    expect(calls, ['reschedule', 'slot:empty', 'stop:empty']);
  });

  test('a follower (or no role) does nothing', () async {
    parent = false;
    final coordinator = build();
    await coordinator.start();
    rings.add('p1');
    await pumpEventQueue();
    await coordinator.resumed();
    expect(calls, isEmpty);
  });

  test(
    'a failed reschedule or slot read never opens a screen and never throws',
    () async {
      when(() => reschedule(any()))
          .thenAnswer((_) async => const Err(CacheFailure()));
      when(() => getSlot(any()))
          .thenAnswer((_) async => const Err(CacheFailure()));
      await build().start();
      rings.add('p1');
      await pumpEventQueue();
      expect(calls.where((c) => c.startsWith('open')), isEmpty);
    },
  );

  test('resume reschedules and re-checks the ring in progress', () async {
    final coordinator = build();
    await coordinator.start();
    calls.clear();
    await coordinator.resumed();
    expect(calls, ['reschedule', 'active']);
    await coordinator.stop();
  });
}
