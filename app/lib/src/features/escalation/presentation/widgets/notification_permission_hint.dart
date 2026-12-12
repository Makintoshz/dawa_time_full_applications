import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../localization/localization.dart';
import '../bloc/notification_permission_bloc.dart';

class NotificationPermissionHint extends StatefulWidget {
  const NotificationPermissionHint({super.key});

  @override
  State<NotificationPermissionHint> createState() =>
      _NotificationPermissionHintState();
}

class _NotificationPermissionHintState
    extends State<NotificationPermissionHint> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => context.read<NotificationPermissionBloc>().add(
        const NotificationPermissionChecked(),
      ),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocBuilder<NotificationPermissionBloc, NotificationPermissionState>(
      builder: (context, state) => !state.showHint
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenMargin,
                AppSpacing.screenMargin,
                AppSpacing.screenMargin,
                0,
              ),
              child: Container(
                key: const Key('notification_permission_hint'),
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.s4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceRaised,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.borderHairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.notificationPermissionHint,
                      style: AppTypography.body.copyWith(
                        color: AppColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s3),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: AppSpacing.touchMin,
                      ),
                      child: OutlinedButton(
                        key: const Key('notification_permission_open_settings'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(
                            AppSpacing.touchMin,
                          ),
                        ),
                        onPressed: () => context
                            .read<NotificationPermissionBloc>()
                            .add(const NotificationPermissionSettingsOpened()),
                        child: Text(l10n.openSettings),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
