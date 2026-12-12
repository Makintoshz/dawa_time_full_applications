import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../lifecycle/deletion_guard.dart';
import '../../features/alarms/data/datasources/alarm_local_datasource.dart';
import '../../features/alarms/data/datasources/confirmation_outbox_local_datasource.dart';
import '../../features/alarms/data/datasources/confirmation_remote_datasource.dart';
import '../../features/alarms/data/repositories/alarm_repository_impl.dart';
import '../../features/alarms/data/repositories/confirmation_outbox_repository_impl.dart';
import '../../features/alarms/data/services/alarm_texts.dart';
import '../../features/alarms/domain/entities/alarm_slot.dart';
import '../../features/alarms/domain/repositories/alarm_repository.dart';
import '../../features/alarms/domain/repositories/confirmation_outbox_repository.dart';
import '../../features/alarms/domain/usecases/cancel_all_alarms.dart';
import '../../features/alarms/domain/usecases/check_alarm_permissions.dart';
import '../../features/alarms/domain/usecases/clear_local_confirmations.dart';
import '../../features/alarms/domain/usecases/confirm_slot.dart';
import '../../features/alarms/domain/usecases/get_active_ring.dart';
import '../../features/alarms/domain/usecases/get_ring_slot.dart';
import '../../features/alarms/domain/usecases/request_alarm_permission.dart';
import '../../features/alarms/domain/usecases/send_pending_confirmations.dart';
import '../../features/alarms/domain/usecases/reschedule_alarms.dart';
import '../../features/alarms/domain/usecases/stop_ring.dart';
import '../../features/alarms/domain/usecases/watch_rings.dart';
import '../../features/alarms/presentation/bloc/alarm_bloc.dart';
import '../../features/alarms/presentation/bloc/alarm_permission_bloc.dart';
import '../../features/alarms/domain/usecases/get_parent_doses.dart';
import '../../features/alarms/domain/usecases/watch_confirmations.dart';
import '../../features/battery/data/services/android_battery_settings.dart';
import '../../features/battery/data/services/prefs_battery_guidance_store.dart';
import '../../features/battery/domain/services/battery_guidance_store.dart';
import '../../features/battery/domain/services/battery_settings.dart';
import '../../features/battery/presentation/bloc/battery_first_run_bloc.dart';
import '../../features/battery/presentation/bloc/battery_guidance_bloc.dart';
import '../../features/board/data/datasources/board_remote_datasource.dart';
import '../../features/board/data/repositories/board_repository_impl.dart';
import '../../features/board/domain/repositories/board_repository.dart';
import '../../features/board/domain/usecases/get_today_board.dart';
import '../../features/board/presentation/bloc/today_board_bloc.dart';
import '../../features/escalation/data/services/firebase_notification_permission_source.dart';
import '../../features/escalation/data/services/firebase_push_message_source.dart';
import '../../features/escalation/data/services/local_missed_dose_notifications.dart';
import '../../features/escalation/data/services/missed_dose_texts.dart';
import '../../features/escalation/domain/services/dose_missed_signals.dart';
import '../../features/escalation/domain/services/missed_dose_notifications.dart';
import '../../features/escalation/domain/services/notification_permission_source.dart';
import '../../features/escalation/domain/services/push_message_source.dart';
import '../../features/escalation/presentation/bloc/notification_permission_bloc.dart';
import '../../features/medicines/data/datasources/medicines_remote_datasource.dart';
import '../../features/medicines/data/repositories/medicines_repository_impl.dart';
import '../../features/medicines/data/services/image_picker_photo_picker.dart';
import '../../features/medicines/domain/repositories/medicines_repository.dart';
import '../../features/medicines/domain/services/photo_picker.dart';
import '../../features/medicines/domain/usecases/delete_medicine.dart';
import '../../features/medicines/domain/usecases/get_current_medicine_photo.dart';
import '../../features/medicines/domain/usecases/get_medicine_photo.dart';
import '../../features/medicines/domain/usecases/get_medicines.dart';
import '../../features/medicines/domain/usecases/save_medicine.dart';
import '../../features/medicines/domain/usecases/set_medicine_paused.dart';
import '../../features/medicines/domain/usecases/upload_medicine_photo.dart';
import '../../features/medicines/presentation/bloc/medicines_list_bloc.dart';
import '../../features/onboarding/data/datasources/device_info_datasource.dart';
import '../../features/onboarding/data/datasources/device_local_datasource.dart';
import '../../features/onboarding/data/datasources/device_remote_datasource.dart';
import '../../features/onboarding/data/repositories/device_repository_impl.dart';
import '../../features/onboarding/domain/repositories/device_repository.dart';
import '../../features/onboarding/domain/repositories/push_token_provider.dart';
import '../../features/onboarding/domain/usecases/get_device_session.dart';
import '../../features/onboarding/domain/usecases/register_device.dart';
import '../../features/onboarding/domain/usecases/reset_on_fresh_install.dart';
import '../../features/onboarding/domain/usecases/start_push_token_sync.dart';
import '../../features/onboarding/presentation/bloc/mode_choice_bloc.dart';
import '../../features/parent_home/presentation/bloc/parent_doses_bloc.dart';
import '../../features/pairing/data/datasources/pairing_remote_datasource.dart';
import '../../features/pairing/data/repositories/pairing_repository_impl.dart';
import '../../features/pairing/data/services/permission_handler_settings_opener.dart';
import '../../features/pairing/data/services/wakelock_screen_awake.dart';
import '../../features/pairing/domain/repositories/pairing_repository.dart';
import '../../features/pairing/domain/services/app_settings_opener.dart';
import '../../features/pairing/domain/services/screen_awake.dart';
import '../../features/pairing/domain/usecases/check_pairing_code.dart';
import '../../features/pairing/domain/usecases/claim_pairing_code.dart';
import '../../features/pairing/domain/usecases/get_parent_pairing_state.dart';
import '../../features/pairing/domain/usecases/inspect_pairing_code.dart';
import '../../features/pairing/domain/usecases/issue_pairing_code.dart';
import '../../features/pairing/domain/usecases/recover_replaced_parent_device.dart';
import '../../features/pairing/domain/usecases/verify_parent_pairing.dart';
import '../../features/pairing/presentation/bloc/claim_bloc.dart';
import '../../features/pairing/presentation/bloc/parent_status_bloc.dart';
import '../../features/pairing/presentation/bloc/qr_panel_bloc.dart';
import '../../features/parents/data/datasources/parents_remote_datasource.dart';
import '../../features/parents/data/repositories/parents_repository_impl.dart';
import '../../features/parents/domain/repositories/parents_repository.dart';
import '../../features/parents/domain/usecases/get_linked_parents.dart';
import '../../features/parents/domain/usecases/unlink_parent.dart';
import '../../features/parents/presentation/bloc/parents_list_bloc.dart';
import '../../features/onboarding/domain/entities/device_role.dart';
import '../../features/settings/data/repositories/prefs_language_repository.dart';
import '../../features/settings/data/services/package_info_app_version_source.dart';
import '../../features/settings/domain/repositories/language_repository.dart';
import '../../features/settings/domain/services/app_version_source.dart';
import '../../features/settings/domain/usecases/delete_all_data.dart';
import '../../features/settings/domain/usecases/start_over_unpaired.dart';
import '../../features/settings/domain/usecases/wipe_local_device.dart';
import '../../features/settings/presentation/bloc/delete_all_bloc.dart';
import '../../features/settings/presentation/bloc/start_over_cubit.dart';
import '../../features/sync/data/datasources/sync_local_datasource.dart';
import '../../features/sync/data/datasources/sync_remote_datasource.dart';
import '../../features/sync/data/repositories/sync_repository_impl.dart';
import '../../features/sync/data/services/firebase_sync_signal_source.dart';
import '../../features/sync/data/services/workmanager_background_sync_scheduler.dart';
import '../../features/sync/domain/repositories/sync_repository.dart';
import '../../features/sync/domain/services/background_sync_scheduler.dart';
import '../../features/sync/domain/services/profile_deleted_signals.dart';
import '../../features/sync/domain/services/sync_signal_source.dart';
import '../../features/sync/domain/usecases/clear_deleted_profile_data.dart';
import '../../features/sync/domain/usecases/forget_deleted_profile.dart';
import '../../features/sync/domain/usecases/clear_local_parent_copy.dart';
import '../../features/sync/domain/usecases/get_local_snapshot.dart';
import '../../features/sync/domain/usecases/handle_sync_signal.dart';
import '../../features/sync/domain/usecases/schedule_background_sync.dart';
import '../../features/sync/domain/usecases/sync_parent_snapshot.dart';
import '../../features/sync/presentation/bloc/parent_medicines_bloc.dart';
import '../alarm/alarm_engine.dart';
import '../alarm/alarm_permission.dart';
import '../alarm/alarm_permission_service_impl.dart';
import '../alarm/haptics.dart';
import '../alarm/platform_info.dart';
import '../alarm/select_alarm_engine.dart';
import '../config/app_config.dart';
import '../usecases/usecase.dart';
import '../utils/logger.dart';
import '../network/connectivity_bloc.dart';
import '../network/connectivity_plus_source.dart';
import '../network/connectivity_source.dart';
import '../network/dio_client.dart';
import '../push/firebase_push_service.dart';
import '../storage/app_database.dart';
import '../storage/photo_file_store.dart';

final GetIt sl = GetIt.instance;

Future<void> configureDependencies(AppConfig config) async {
  if (sl.isRegistered<AppConfig>()) return;

  sl.registerSingleton<AppConfig>(config);
  sl.registerSingleton<SharedPreferences>(
    await SharedPreferences.getInstance(),
  );
  sl.registerLazySingleton<FlutterSecureStorage>(
    () => const FlutterSecureStorage(
      iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
    ),
  );
  sl.registerLazySingleton<Dio>(
    () => buildDio(
      baseUrl: config.apiV1BaseUrl,
      readToken: () => sl<DeviceLocalDataSource>().readToken(),
    ),
  );
  sl.registerLazySingleton<PushTokenProvider>(() => FirebasePushService());
  sl.registerLazySingleton<DeletionGuard>(DeletionGuard.new);
  sl.registerLazySingleton<AppDatabase>(
    () => AppDatabase(
      factory: databaseFactory,
      path: () async => p.join(await getDatabasesPath(), AppDatabase.fileName),
    ),
  );
  sl.registerLazySingleton<PhotoFileStore>(
    () => LocalPhotoFileStore(baseDirectory: getApplicationSupportDirectory),
  );
  sl.registerLazySingleton<ConnectivitySource>(() => ConnectivityPlusSource());
  sl.registerFactory(() => ConnectivityBloc(source: sl()));

  initOnboardingFeature();
  initParentsFeature();
  initPairingFeature();
  initMedicinesFeature();
  initSyncFeature();
  initAlarmsFeature();
  initBatteryFeature();
  initEscalationFeature();
  initBoardFeature();
  initSettingsFeature();
}

void initOnboardingFeature() {
  sl.registerLazySingleton<DeviceLocalDataSource>(
    () => DeviceLocalDataSourceImpl(secureStorage: sl(), prefs: sl()),
  );
  sl.registerLazySingleton<DeviceRemoteDataSource>(
    () => DeviceRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<DeviceInfoDataSource>(
    () => DeviceInfoDataSourceImpl(),
  );
  sl.registerLazySingleton<DeviceRepository>(
    () => DeviceRepositoryImpl(remote: sl(), local: sl(), info: sl()),
  );

  sl.registerFactory(() => GetDeviceSession(sl()));
  sl.registerFactory(() => RegisterDevice(sl()));
  sl.registerFactory(() => ResetOnFreshInstall(sl()));
  sl.registerFactory(() => StartPushTokenSync(sl(), sl()));

  sl.registerFactory(() => ModeChoiceBloc(registerDevice: sl()));
}

void initParentsFeature() {
  sl.registerLazySingleton<ParentsRemoteDataSource>(
    () => ParentsRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<ParentsRepository>(
    () => ParentsRepositoryImpl(sl()),
  );

  sl.registerFactory(() => GetLinkedParents(sl()));
  sl.registerFactory(() => UnlinkParent(sl()));

  sl.registerFactory(
    () => ParentsListBloc(
      getLinkedParents: sl(),
      unlinkParent: sl(),
      doseMissed: sl<DoseMissedSignals>().stream,
      profileDeleted: sl<ProfileDeletedSignals>().stream,
    ),
  );
}

void initPairingFeature() {
  sl.registerLazySingleton<PairingRemoteDataSource>(
    () => PairingRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<PairingRepository>(
    () => PairingRepositoryImpl(remote: sl(), local: sl()),
  );
  sl.registerLazySingleton<ScreenAwake>(() => const WakelockScreenAwake());
  sl.registerLazySingleton<AppSettingsOpener>(
    () => const PermissionHandlerSettingsOpener(),
  );

  sl.registerFactory(() => GetParentPairingState(sl()));
  sl.registerFactory(() => IssuePairingCode(sl()));
  sl.registerFactory(() => CheckPairingCode(sl()));
  sl.registerFactory(() => InspectPairingCode(sl()));
  sl.registerFactory(() => ClaimPairingCode(sl()));
  sl.registerFactory(() => VerifyParentPairing(sl()));
  sl.registerFactory(
    () => RecoverReplacedParentDevice(
      registerDevice: sl(),
      repository: sl(),
      clearLocal: sl(),
      cancelAlarms: sl(),
      clearConfirmations: sl(),
      deleting: sl(),
    ),
  );

  sl.registerFactory(
    () => ParentStatusBloc(
      getState: sl(),
      verify: sl(),
      recover: sl(),
      forgetDeleted: sl(),
      deleting: sl(),
      profileDeleted: sl<ProfileDeletedSignals>().stream,
    ),
  );
  sl.registerFactory(() => QrPanelBloc(issue: sl(), check: sl()));
  sl.registerFactory(
    () => ClaimBloc(inspect: sl(), claim: sl(), getLinkedParents: sl()),
  );
}

void initMedicinesFeature() {
  sl.registerLazySingleton<MedicinesRemoteDataSource>(
    () => MedicinesRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<MedicinesRepository>(
    () => MedicinesRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<PhotoPicker>(() => ImagePickerPhotoPicker());

  sl.registerFactory(() => GetMedicines(sl()));
  sl.registerFactory(() => SaveMedicine(sl()));
  sl.registerFactory(() => UploadMedicinePhoto(sl()));
  sl.registerFactory(() => GetMedicinePhoto(sl()));
  sl.registerFactory(() => GetCurrentMedicinePhoto(sl()));
  sl.registerFactory(() => SetMedicinePaused(sl()));
  sl.registerFactory(() => DeleteMedicine(sl()));

  sl.registerFactoryParam<MedicinesListBloc, String, void>(
    (profileId, _) =>
        MedicinesListBloc(getMedicines: sl(), profileId: profileId),
  );
}

void initSyncFeature() {
  sl.registerLazySingleton<SyncRemoteDataSource>(
    () => SyncRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<SyncLocalDataSource>(
    () => SyncLocalDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<SyncRepository>(
    () => SyncRepositoryImpl(
      remote: sl(),
      local: sl(),
      info: sl(),
      photos: sl(),
      pairedProfileId: () => sl<DeviceLocalDataSource>().readPairedProfileId(),
      onStored: () async {
        final result = await sl<RescheduleAlarms>()(const NoParams());
        if (result.isFailure) {
          AppLogger.warning(
            'reschedule after store failed',
            result.failureOrNull,
          );
        }
      },
    ),
  );
  sl.registerLazySingleton<SyncSignalSource>(() => FirebaseSyncSignalSource());
  sl.registerLazySingleton<BackgroundSyncScheduler>(
    () => WorkmanagerBackgroundSyncScheduler(),
  );

  sl.registerFactory(() => SyncParentSnapshot(sl()));
  sl.registerFactory(() => GetLocalSnapshot(sl()));
  sl.registerFactory(() => HandleSyncSignal(sl()));
  sl.registerFactory(() => ClearLocalParentCopy(sl()));
  sl.registerFactory(() => ScheduleBackgroundSync(sl()));
  sl.registerFactory(
    () => ClearDeletedProfileData(
      cancelAlarms: sl(),
      clearLocal: sl(),
      clearConfirmations: sl(),
    ),
  );
  sl.registerFactory(
    () => ForgetDeletedProfile(repository: sl(), clearData: sl()),
  );

  sl.registerFactory(
    () => ParentMedicinesBloc(
      getLocal: sl(),
      sync: sl(),
      handleSignal: sl(),
      signals: sl(),
      connectivity: sl(),
      schedule: sl(),
      sendOutbox: sl(),
    ),
  );
}

void initAlarmsFeature() {
  sl.registerLazySingleton<PlatformInfo>(() => PlatformInfo.current());
  sl.registerLazySingleton<AlarmEngine>(() => selectAlarmEngine(sl()));
  sl.registerLazySingleton<AlarmPermissionService>(
    () => alarmPermissionServiceFor(sl(), settings: sl()),
  );
  sl.registerLazySingleton<Haptics>(() => const SystemHaptics());

  sl.registerLazySingleton<AlarmLocalDataSource>(
    () => AlarmLocalDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<AlarmTexts>(
    () => LocalizedAlarmTexts(languages: sl()),
  );
  sl.registerLazySingleton<ConfirmationOutboxLocalDataSource>(
    () => ConfirmationOutboxLocalDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<ConfirmationRemoteDataSource>(
    () => ConfirmationRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<ConfirmationOutboxRepository>(
    () => ConfirmationOutboxRepositoryImpl(local: sl(), remote: sl()),
  );
  sl.registerLazySingleton<AlarmRepository>(
    () => AlarmRepositoryImpl(
      engine: sl(),
      local: sl(),
      readSnapshot: () => sl<SyncRepository>().readLocal(),
      deviceZone: () async =>
          (await sl<DeviceInfoDataSource>().read()).timezone,
      pairedProfileId: () => sl<DeviceLocalDataSource>().readPairedProfileId(),
      texts: sl(),
    ),
  );

  sl.registerFactory(() => RescheduleAlarms(sl()));
  sl.registerFactory(() => GetRingSlot(sl()));
  sl.registerFactory(() => ConfirmSlot(sl()));
  sl.registerFactory(() => StopRing(sl()));
  sl.registerFactory(() => CancelAllAlarms(sl()));
  sl.registerFactory(() => ClearLocalConfirmations(sl()));
  sl.registerFactory(() => SendPendingConfirmations(sl()));
  sl.registerFactory(() => WatchRings(sl()));
  sl.registerFactory(() => GetActiveRing(sl()));
  sl.registerFactory(() => CheckAlarmPermissions(sl()));
  sl.registerFactory(() => RequestAlarmPermission(sl()));
  sl.registerFactory(() => GetParentDoses(sl()));
  sl.registerFactory(() => WatchConfirmations(sl()));

  sl.registerFactoryParam<AlarmBloc, AlarmSlot, void>(
    (slot, _) => AlarmBloc(
      slot: slot,
      confirm: sl(),
      stopRing: sl(),
      haptics: sl(),
      sendOutbox: sl(),
    ),
  );
  sl.registerFactory(() => AlarmPermissionBloc(check: sl(), request: sl()));
  sl.registerFactory(
    () => ParentDosesBloc(getDoses: sl(), watchConfirmations: sl()),
  );
}

void initBatteryFeature() {
  sl.registerLazySingleton<BatterySettings>(
    () => AndroidBatterySettings(settings: sl()),
  );
  sl.registerLazySingleton<BatteryGuidanceStore>(
    () => PrefsBatteryGuidanceStore(sl()),
  );

  sl.registerFactory(() => BatteryGuidanceBloc(settings: sl()));
  sl.registerFactory(() => BatteryFirstRunBloc(platform: sl(), store: sl()));
}

void initEscalationFeature() {
  sl.registerLazySingleton<LocalNotificationsPlugin>(
    () => FlutterLocalNotificationsAdapter(),
  );
  sl.registerLazySingleton<MissedDoseTexts>(
    () => LocalizedMissedDoseTexts(languages: sl()),
  );
  sl.registerLazySingleton<MissedDoseNotifications>(
    () => LocalMissedDoseNotifications(plugin: sl(), texts: sl()),
  );
  sl.registerLazySingleton<PushMessageSource>(
    () => FirebasePushMessageSource(),
  );
  sl.registerLazySingleton<DoseMissedSignals>(() => DoseMissedSignals(sl()));
  sl.registerLazySingleton<ProfileDeletedSignals>(
    () => ProfileDeletedSignals(sl()),
  );
  sl.registerLazySingleton<NotificationPermissionSource>(
    () => FirebaseNotificationPermissionSource(prefs: sl()),
  );

  sl.registerFactory(
    () => NotificationPermissionBloc(source: sl(), settings: sl()),
  );
}

void initBoardFeature() {
  sl.registerLazySingleton<BoardRemoteDataSource>(
    () => BoardRemoteDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<BoardRepository>(() => BoardRepositoryImpl(sl()));

  sl.registerFactory(() => GetTodayBoard(sl()));

  sl.registerFactoryParam<TodayBoardBloc, String, void>(
    (profileId, _) => TodayBoardBloc(
      getTodayBoard: sl(),
      profileId: profileId,
      doseMissed: sl<DoseMissedSignals>().stream,
    ),
  );
}

void initSettingsFeature() {
  sl.registerLazySingleton<LanguageRepository>(
    () => PrefsLanguageRepository(sl()),
  );
  sl.registerLazySingleton<AppVersionSource>(
    () => const PackageInfoAppVersionSource(),
  );

  sl.registerFactory(
    () => WipeLocalDevice(
      pushTokens: sl(),
      cancelAlarms: sl(),
      notifications: sl(),
      isAndroid: () => sl<PlatformInfo>().isAndroid,
      clearLocal: sl(),
      clearConfirmations: sl(),
      devices: sl(),
    ),
  );
  sl.registerFactory(
    () => DeleteAllData(devices: sl(), wipe: sl(), guard: sl()),
  );
  sl.registerFactory(
    () => StartOverUnpaired(
      devices: sl(),
      wipe: sl(),
      guard: sl(),
      languages: sl(),
    ),
  );

  sl.registerFactoryParam<DeleteAllBloc, DeviceRole, void>(
    (role, _) => DeleteAllBloc(deleteAll: sl(), role: role),
  );
  sl.registerFactory(() => StartOverCubit(sl()));
}
