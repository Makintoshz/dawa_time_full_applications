import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:workmanager/workmanager.dart';

import '../../features/alarms/domain/usecases/reschedule_alarms.dart';
import '../../features/alarms/domain/usecases/send_pending_confirmations.dart';
import '../../features/sync/domain/usecases/clear_deleted_profile_data.dart';
import '../../features/sync/domain/usecases/sync_parent_snapshot.dart';
import '../config/app_config.dart';
import '../di/injection.dart';
import '../error/failures.dart';
import '../usecases/usecase.dart';
import '../utils/logger.dart';

abstract final class BackgroundSyncTask {
  static const String uniqueName = 'com.dawatime.app.backgroundSync';
  static const String taskName = 'com.dawatime.app.backgroundSync';
  static const Duration frequency = Duration(minutes: 15);
}

@pragma('vm:entry-point')
void backgroundSyncDispatcher() {
  Workmanager().executeTask(
    (_, _) => runBackgroundSyncTask(
      configure: () => configureDependencies(
        AppConfig.resolve(AppConfig.rawApiBaseUrl, isRelease: kReleaseMode),
      ),
      resolve: () => sl<SyncParentSnapshot>(),
      reschedule: () => sl<RescheduleAlarms>(),
      sendOutbox: () => sl<SendPendingConfirmations>(),
      clearDeleted: () => sl<ClearDeletedProfileData>(),
    ),
  );
}

Future<bool> runBackgroundSyncTask({
  required Future<void> Function() configure,
  required SyncParentSnapshot Function() resolve,
  required RescheduleAlarms Function() reschedule,
  required SendPendingConfirmations Function() sendOutbox,
  required ClearDeletedProfileData Function() clearDeleted,
}) async {
  try {
    await configure();
  } catch (e) {
    AppLogger.warning('background task setup failed', e);
    return true;
  }
  try {
    final result = await resolve()(const NoParams());
    if (result.isFailure) {
      AppLogger.warning('background task sync failed', result.failureOrNull);
    }
    if (result.failureOrNull is NotFoundFailure) {
      final cleared = await clearDeleted()(const NoParams());
      if (cleared.isFailure) {
        AppLogger.warning(
          'background task profile wipe failed',
          cleared.failureOrNull,
        );
      }
    }
  } catch (e) {
    AppLogger.warning('background task sync failed', e);
  }
  try {
    final result = await reschedule()(const NoParams());
    if (result.isFailure) {
      AppLogger.warning(
        'background task reschedule failed',
        result.failureOrNull,
      );
    }
  } catch (e) {
    AppLogger.warning('background task reschedule failed', e);
  }
  try {
    final result = await sendOutbox()(const NoParams());
    if (result.isFailure) {
      AppLogger.warning(
        'background task outbox send failed',
        result.failureOrNull,
      );
    }
  } catch (e) {
    AppLogger.warning('background task outbox send failed', e);
  }
  return true;
}
