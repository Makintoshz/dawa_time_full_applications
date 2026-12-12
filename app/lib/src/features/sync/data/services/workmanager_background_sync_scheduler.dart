import 'dart:io' show Platform;

import 'package:workmanager/workmanager.dart';

import '../../../../core/push/background_sync_task.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/services/background_sync_scheduler.dart';

typedef WorkmanagerInitialize = Future<void> Function();

typedef WorkmanagerRegisterPeriodic = Future<void> Function(
  String uniqueName,
  String taskName, {
  Duration? frequency,
  ExistingPeriodicWorkPolicy? existingWorkPolicy,
  Constraints? constraints,
});

final class WorkmanagerBackgroundSyncScheduler
    implements BackgroundSyncScheduler {
  WorkmanagerBackgroundSyncScheduler({
    WorkmanagerInitialize? initialize,
    WorkmanagerRegisterPeriodic? registerPeriodic,
    bool Function()? isSupported,
  }) : _isSupported =
           isSupported ?? (() => Platform.isAndroid || Platform.isIOS),
       _initialize =
           initialize ??
           (() => Workmanager().initialize(backgroundSyncDispatcher)),
       _registerPeriodic = registerPeriodic ?? _defaultRegister;

  final bool Function() _isSupported;
  final WorkmanagerInitialize _initialize;
  final WorkmanagerRegisterPeriodic _registerPeriodic;
  Future<void>? _initialized;

  static Future<void> _defaultRegister(
    String uniqueName,
    String taskName, {
    Duration? frequency,
    ExistingPeriodicWorkPolicy? existingWorkPolicy,
    Constraints? constraints,
  }) => Workmanager().registerPeriodicTask(
    uniqueName,
    taskName,
    frequency: frequency,
    existingWorkPolicy: existingWorkPolicy,
    constraints: constraints,
  );

  @override
  Future<void> ensureScheduled() async {
    if (!_isSupported()) return;
    try {
      final init = _initialized ??= _initialize();
      try {
        await init;
      } catch (_) {
        _initialized = null;
        rethrow;
      }
      await _registerPeriodic(
        BackgroundSyncTask.uniqueName,
        BackgroundSyncTask.taskName,
        frequency: BackgroundSyncTask.frequency,
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } catch (e) {
      AppLogger.warning('background sync not scheduled', e);
    }
  }
}
