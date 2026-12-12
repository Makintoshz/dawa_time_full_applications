import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/colors.dart';
import '../features/alarms/domain/entities/alarm_slot.dart';
import '../features/alarms/presentation/pages/alarm_page.dart';
import '../features/battery/presentation/pages/battery_guidance_page.dart';
import '../features/medicines/domain/entities/medicine.dart';
import '../features/medicines/presentation/pages/medicine_form_page.dart';
import '../features/medicines/presentation/pages/parent_detail_page.dart';
import '../features/onboarding/domain/entities/device_role.dart';
import '../features/onboarding/presentation/bloc/session_bloc.dart';
import '../features/onboarding/presentation/pages/mode_choice_page.dart';
import '../features/pairing/domain/entities/parent_profile_summary.dart';
import '../features/pairing/presentation/pages/qr_panel_page.dart';
import '../features/pairing/presentation/pages/scan_page.dart';
import '../features/parent_home/presentation/pages/parent_home_page.dart';
import '../features/parents/presentation/pages/parents_list_page.dart';
import '../features/settings/presentation/pages/about_page.dart';
import '../features/settings/presentation/pages/follower_settings_page.dart';
import '../features/settings/presentation/pages/parent_settings_page.dart';
import '../localization/localization.dart';

abstract final class Routes {
  static const String modeChoice = '/welcome';
  static const String parentHome = '/parent';
  static const String parentsList = '/parents';
  static const String parentSettings = '/parent/settings';
  static const String parentPair = '/parent/pair';

  static const String parentBattery = '/parent/battery';

  static const String parentAlarm = '/parent/alarm';
  static const String parentsScan = '/parents/scan';

  static const String followerSettings = '/parents/settings';

  static const String followerAbout = '/parents/settings/about';

  static String parentDetail(String profileId) =>
      '$parentsList/${Uri.encodeComponent(profileId)}';

  static String medicineNew(String profileId) =>
      '${parentDetail(profileId)}/medicines/new';

  static String medicineEdit(String profileId, String medicineId) =>
      '${parentDetail(profileId)}/medicines/${Uri.encodeComponent(medicineId)}/edit';
}

String? roleRedirect({required DeviceRole? role, required String location}) {
  final home = switch (role) {
    null => Routes.modeChoice,
    DeviceRole.parent => Routes.parentHome,
    DeviceRole.follower => Routes.parentsList,
  };
  final inArea = location == home || location.startsWith('$home/');
  return inArea ? null : home;
}

final class StreamListenable extends ChangeNotifier {
  StreamListenable(Stream<Object?> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

final class AppRouter {
  AppRouter(SessionBloc session) : _refresh = StreamListenable(session.stream) {
    router = GoRouter(
      initialLocation:
          roleRedirect(role: session.state.role, location: '') ??
          Routes.modeChoice,
      refreshListenable: _refresh,
      redirect: (context, state) => roleRedirect(
        role: session.state.role,
        location: state.matchedLocation,
      ),
      errorBuilder: (context, state) => const _NotFoundPage(),
      routes: [
        GoRoute(
          path: Routes.modeChoice,
          builder: (context, state) => const ModeChoicePage(),
        ),
        GoRoute(
          path: Routes.parentHome,
          builder: (context, state) => const ParentHomePage(),
          routes: [
            GoRoute(
              path: 'settings',
              builder: (context, state) => const ParentSettingsPage(),
            ),
            GoRoute(
              path: 'pair',
              builder: (context, state) => const QrPanelPage(),
            ),
            GoRoute(
              path: 'battery',
              builder: (context, state) => const BatteryGuidancePage(),
            ),
            GoRoute(
              path: 'alarm',
              builder: (context, state) => switch (state.extra) {
                final AlarmSlot slot => AlarmPage(slot: slot),
                _ => const _NotFoundPage(),
              },
            ),
          ],
        ),
        GoRoute(
          path: Routes.parentsList,
          builder: (context, state) => const ParentsListPage(),
          routes: [
            GoRoute(
              path: 'scan',
              builder: (context, state) => const ScanPage(),
            ),
            GoRoute(
              path: 'settings',
              builder: (context, state) => const FollowerSettingsPage(),
              routes: [
                GoRoute(
                  path: 'about',
                  builder: (context, state) => const AboutPage(),
                ),
              ],
            ),
            GoRoute(
              path: ':profileId',
              builder: (context, state) => switch (state.extra) {
                final ParentProfileSummary parent
                    when parent.id == state.pathParameters['profileId'] =>
                  ParentDetailPage(
                    profileId: parent.id,
                    displayName: parent.displayName,
                  ),
                _ => const _NotFoundPage(),
              },
              routes: [
                GoRoute(
                  path: 'medicines/new',
                  builder: (context, state) => MedicineFormPage(
                    profileId: state.pathParameters['profileId']!,
                  ),
                ),
                GoRoute(
                  path: 'medicines/:medicineId/edit',
                  builder: (context, state) => switch (state.extra) {
                    final Medicine medicine
                        when medicine.id ==
                            state.pathParameters['medicineId'] =>
                      MedicineFormPage(
                        profileId: medicine.profileId,
                        initial: medicine,
                      ),
                    _ => const _NotFoundPage(),
                  },
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  final StreamListenable _refresh;
  late final GoRouter router;

  void dispose() {
    router.dispose();
    _refresh.dispose();
  }
}

class _NotFoundPage extends StatelessWidget {
  const _NotFoundPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Text(context.l10n.pageNotFound, style: AppTypography.body),
      ),
    );
  }
}
