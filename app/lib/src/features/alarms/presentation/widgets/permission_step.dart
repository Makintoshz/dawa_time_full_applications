import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/alarm/alarm_permission.dart';
import '../../../../core/constants/colors.dart';
import '../../../../localization/localization.dart';
import '../bloc/alarm_permission_bloc.dart';

class PermissionStep extends StatelessWidget {
  const PermissionStep({super.key, required this.missing});

  final List<AlarmPermission> missing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: ListView(
              key: const Key('permission_step'),
              padding: const EdgeInsets.all(AppSpacing.parentScreenMargin),
              children: [
                Text(
                  l10n.permissionStepTitle,
                  style: AppTypography.parentTitle,
                  textAlign: TextAlign.center,
                ),
                for (final permission in missing) ...[
                  const SizedBox(height: AppSpacing.s6),
                  Text(
                    _reason(l10n, permission),
                    key: Key('permission_reason_${permission.name}'),
                    style: AppTypography.parentBody,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  FilledButton(
                    key: Key('permission_allow_${permission.name}'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                        AppSpacing.parentTouchMin,
                      ),
                      textStyle: AppTypography.parentButton,
                    ),
                    onPressed: () => context.read<AlarmPermissionBloc>().add(
                      AlarmPermissionRequested(permission),
                    ),
                    child: Text(l10n.permissionAllow),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _reason(AppLocalizations l10n, AlarmPermission permission) =>
      switch (permission) {
        AlarmPermission.notification => l10n.permissionNotificationReason,
        AlarmPermission.exactAlarm ||
        AlarmPermission.alarmKit => l10n.permissionAlarmReason,
        AlarmPermission.fullScreen => l10n.permissionFullScreenReason,
      };
}
