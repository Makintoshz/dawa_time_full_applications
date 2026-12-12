import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;

import '../../features/escalation/domain/entities/dose_missed_signal.dart';
import '../../features/escalation/domain/services/missed_dose_notifications.dart';
import '../../features/onboarding/data/datasources/device_local_datasource.dart';
import '../../features/onboarding/domain/entities/device_role.dart';
import '../../features/sync/domain/entities/profile_deleted_signal.dart';
import '../../features/sync/domain/entities/sync_signal.dart';
import '../../features/sync/domain/usecases/clear_deleted_profile_data.dart';
import '../alarm/platform_info.dart';
import '../../features/sync/domain/usecases/handle_sync_signal.dart';
import '../config/app_config.dart';
import '../di/injection.dart';
import '../usecases/usecase.dart';
import '../utils/logger.dart';

@pragma('vm:entry-point')
Future<void> firebaseBackgroundMessageHandler(RemoteMessage message) async {
  Future<void> configure() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    await configureDependencies(
      AppConfig.resolve(AppConfig.rawApiBaseUrl, isRelease: kReleaseMode),
    );
  }

  await handleBackgroundSyncMessage(
    message.data,
    configure: configure,
    resolve: () => sl<HandleSyncSignal>(),
  );
  await handleBackgroundDoseMissedMessage(
    message.data,
    configure: configure,
    isAndroid: () => PlatformInfo.current().isAndroid,
    isFollower: () async =>
        (await sl<DeviceLocalDataSource>().readSession())?.role ==
        DeviceRole.follower,
    show: (signal) => sl<MissedDoseNotifications>().show(signal),
  );
  await handleBackgroundProfileDeletedMessage(
    message.data,
    configure: configure,
    isParent: () async =>
        (await sl<DeviceLocalDataSource>().readSession())?.role ==
        DeviceRole.parent,
    pairedProfileId: () => sl<DeviceLocalDataSource>().readPairedProfileId(),
    clear: () => sl<ClearDeletedProfileData>(),
  );
}

Future<void> handleBackgroundSyncMessage(
  Map<String, dynamic> data, {
  required Future<void> Function() configure,
  required HandleSyncSignal Function() resolve,
}) async {
  final signal = SyncSignal.tryParse(data);
  if (signal == null) return;
  try {
    await configure();
    final result = await resolve()(signal);
    if (result.isFailure) {
      AppLogger.warning('background sync failed', result.failureOrNull);
    }
  } catch (e) {
    AppLogger.warning('background sync failed', e);
  }
}

Future<void> handleBackgroundDoseMissedMessage(
  Map<String, dynamic> data, {
  required Future<void> Function() configure,
  required bool Function() isAndroid,
  required Future<bool> Function() isFollower,
  required Future<void> Function(DoseMissedSignal signal) show,
}) async {
  final signal = DoseMissedSignal.tryParse(data);
  if (signal == null) return;
  try {
    if (!isAndroid()) return;
    await configure();
    if (!await isFollower()) return;
    await show(signal);
  } catch (e) {
    AppLogger.warning('missed-dose notification failed', e);
  }
}

Future<void> handleBackgroundProfileDeletedMessage(
  Map<String, dynamic> data, {
  required Future<void> Function() configure,
  required Future<bool> Function() isParent,
  required Future<String?> Function() pairedProfileId,
  required ClearDeletedProfileData Function() clear,
}) async {
  final signal = ProfileDeletedSignal.tryParse(data);
  if (signal == null) return;
  try {
    await configure();
    if (!await isParent()) return;
    if (await pairedProfileId() != signal.profileId) return;
    final result = await clear()(const NoParams());
    if (result.isFailure) {
      AppLogger.warning('background profile wipe failed', result.failureOrNull);
    }
  } catch (e) {
    AppLogger.warning('background profile wipe failed', e);
  }
}
