import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'src/core/alarm/platform_info.dart';
import 'src/core/config/app_config.dart';
import 'src/core/constants/colors.dart';
import 'src/core/di/injection.dart';
import 'src/core/push/background_sync_handler.dart';
import 'src/core/usecases/usecase.dart';
import 'src/core/utils/logger.dart';
import 'src/core/widgets/parent_text_scale.dart';
import 'src/features/alarms/domain/services/slot_planner.dart';
import 'src/features/alarms/domain/entities/alarm_slot.dart';
import 'src/features/alarms/presentation/services/alarm_ring_coordinator.dart';
import 'src/features/escalation/presentation/services/missed_dose_coordinator.dart';
import 'src/features/escalation/presentation/services/router_missed_dose_navigator.dart';
import 'src/features/onboarding/domain/entities/device_role.dart';
import 'src/features/onboarding/domain/usecases/start_push_token_sync.dart';
import 'src/features/onboarding/presentation/bloc/session_bloc.dart';
import 'src/features/onboarding/presentation/bloc/session_state.dart';
import 'src/features/settings/domain/entities/app_language.dart';
import 'src/features/settings/presentation/bloc/language_cubit.dart';
import 'src/localization/localization.dart';
import 'src/routing/routing.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final config = AppConfig.resolve(
    AppConfig.rawApiBaseUrl,
    isRelease: kReleaseMode,
  );
  await configureDependencies(config);
  ensureTimeZoneData();

  try {
    FirebaseMessaging.onBackgroundMessage(firebaseBackgroundMessageHandler);
  } catch (e) {
    AppLogger.warning('background push handler not registered', e);
  }

  final initial = await loadInitialSessionState(
    resetOnFreshInstall: sl(),
    getDeviceSession: sl(),
  );
  final session = SessionBloc(initial: initial, startPushTokenSync: sl());

  final router = AppRouter(session);
  final language = LanguageCubit(sl());
  runApp(DawaApp(session: session, router: router, language: language));

  final coordinator = AlarmRingCoordinator(
    watchRings: sl(),
    getActive: sl(),
    reschedule: sl(),
    getSlot: sl(),
    stopRing: sl(),
    isParent: () => session.state.role == DeviceRole.parent,
    openAlarm: (AlarmSlot slot) =>
        router.router.push<void>(Routes.parentAlarm, extra: slot),
  );
  AppLifecycleListener(onResume: () => unawaited(coordinator.resumed()));
  unawaited(coordinator.start());

  final missedDoses = MissedDoseCoordinator(
    notifications: sl(),
    messages: sl(),
    getLinkedParents: sl(),
    isFollower: () => session.state.role == DeviceRole.follower,
    isAndroid: sl<PlatformInfo>().isAndroid,
    navigator: RouterMissedDoseNavigator(router.router),
  );
  session.stream.listen((state) {
    if (state.role == DeviceRole.follower) unawaited(missedDoses.start());
  });
  unawaited(missedDoses.start());

  if (initial is SessionActive) {
    unawaited(sl<StartPushTokenSync>()(const NoParams()));
  }
}

class DawaApp extends StatelessWidget {
  const DawaApp({
    super.key,
    required this.session,
    required this.router,
    required this.language,
  });

  final SessionBloc session;
  final AppRouter router;
  final LanguageCubit language;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<SessionBloc>.value(value: session),
        BlocProvider<LanguageCubit>.value(value: language),
      ],
      child: BlocBuilder<LanguageCubit, AppLanguage>(
        builder: (context, choice) => MaterialApp.router(
          locale: Locale(choice.languageCode ?? 'en'),
          onGenerateTitle: (context) => context.l10n.appTitle,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          routerConfig: router.router,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => BlocBuilder<SessionBloc, SessionState>(
            buildWhen: (previous, current) => previous.role != current.role,
            builder: (context, state) => ParentTextScale(
              isParent: state.role == DeviceRole.parent,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
