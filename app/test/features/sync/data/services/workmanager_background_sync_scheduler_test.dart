import 'package:app/src/core/push/background_sync_task.dart';
import 'package:app/src/features/sync/data/services/workmanager_background_sync_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workmanager/workmanager.dart';

typedef _Registration = ({
  String uniqueName,
  String taskName,
  Duration? frequency,
  ExistingPeriodicWorkPolicy? policy,
  NetworkType? network,
});

void main() {
  late int initializations;
  late List<_Registration> registrations;
  Object? initError;
  Object? registerError;

  setUp(() {
    initializations = 0;
    registrations = [];
    initError = null;
    registerError = null;
  });

  WorkmanagerBackgroundSyncScheduler build({bool supported = true}) =>
      WorkmanagerBackgroundSyncScheduler(
        isSupported: () => supported,
        initialize: () async {
          initializations++;
          if (initError != null) throw initError!;
        },
        registerPeriodic:
            (
              uniqueName,
              taskName, {
              frequency,
              existingWorkPolicy,
              constraints,
            }) async {
              if (registerError != null) throw registerError!;
              registrations.add((
                uniqueName: uniqueName,
                taskName: taskName,
                frequency: frequency,
                policy: existingWorkPolicy,
                network: constraints?.networkType,
              ));
            },
      );

  test('one periodic registration: unique name, 15 minutes, keep policy, network needed', () async {
    await build().ensureScheduled();

    expect(initializations, 1);
    expect(registrations, [
      (
        uniqueName: 'com.dawatime.app.backgroundSync',
        taskName: BackgroundSyncTask.taskName,
        frequency: const Duration(minutes: 15),
        policy: ExistingPeriodicWorkPolicy.keep,
        network: NetworkType.connected,
      ),
    ]);
  });

  test('initializes once per process', () async {
    final scheduler = build();
    await scheduler.ensureScheduled();
    await scheduler.ensureScheduled();

    expect(initializations, 1);
    expect(registrations, hasLength(2));
  });

  test(
    'errors are swallowed; a failed initialize is tried again next time',
    () async {
      final scheduler = build();
      initError = StateError('no plugin');
      await scheduler.ensureScheduled();
      expect(registrations, isEmpty);

      initError = null;
      registerError = StateError('refused');
      await scheduler.ensureScheduled();
      expect(initializations, 2);

      registerError = null;
      await scheduler.ensureScheduled();
      expect(initializations, 2);
      expect(registrations, hasLength(1));
    },
  );

  test('iOS registers the same periodic task as Android', () async {
    await build().ensureScheduled();

    expect(initializations, 1);
    expect(registrations.single.uniqueName, BackgroundSyncTask.uniqueName);
  });

  test(
    'default platform check: other platforms (the test host) schedule nothing',
    () async {
      final scheduler = WorkmanagerBackgroundSyncScheduler(
        initialize: () async => initializations++,
        registerPeriodic:
            (
              uniqueName,
              taskName, {
              frequency,
              existingWorkPolicy,
              constraints,
            }) async => registrations.add((
              uniqueName: uniqueName,
              taskName: taskName,
              frequency: frequency,
              policy: null,
              network: null,
            )),
      );
      await scheduler.ensureScheduled();

      expect(initializations, 0);
      expect(registrations, isEmpty);
    },
  );

  test(
    'unsupported platforms schedule nothing: no initialize, no registration',
    () async {
      await build(supported: false).ensureScheduled();

      expect(initializations, 0);
      expect(registrations, isEmpty);
    },
  );
}
