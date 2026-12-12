import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/alarm/platform_info.dart';
import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../localization/localization.dart';
import '../../../../routing/routing.dart';
import '../../../onboarding/domain/entities/device_role.dart';
import '../bloc/delete_all_bloc.dart';
import '../widgets/delete_all_scope.dart';
import '../widgets/language_entry.dart';

class ParentSettingsPage extends StatelessWidget {
  const ParentSettingsPage({super.key, this.platform, this.deleteAllBloc});

  final PlatformInfo? platform;

  final DeleteAllBloc? deleteAllBloc;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isAndroid = (platform ?? sl<PlatformInfo>()).isAndroid;
    return DeleteAllScope(
      role: DeviceRole.parent,
      bloc: deleteAllBloc,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.parentSettingsTitle),
          toolbarHeight: AppSpacing.parentTouchMin,
          leadingWidth: AppSpacing.parentTouchMin,
          leading: Navigator.canPop(context)
              ? BackButton(
                  key: const Key('parent_settings_back'),
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(AppSpacing.parentTouchMin),
                  ),
                )
              : null,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.parentScreenMargin),
                children: [
                  FilledButton.icon(
                    key: const Key('parent_settings_add_follower'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                        AppSpacing.parentTouchMin,
                      ),
                      textStyle: AppTypography.parentBody,
                    ),
                    icon: const Icon(Icons.qr_code_2, size: AppSpacing.s6),
                    label: Text(l10n.addFollower),
                    onPressed: () => context.push(Routes.parentPair),
                  ),
                  if (isAndroid) ...[
                    const SizedBox(height: AppSpacing.s4),
                    FilledButton.icon(
                      key: const Key('parent_settings_battery'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(
                          AppSpacing.parentTouchMin,
                        ),
                        textStyle: AppTypography.parentBody,
                      ),
                      icon: const Icon(
                        Icons.battery_charging_full,
                        size: AppSpacing.s6,
                      ),
                      label: Text(l10n.batterySettingsEntry),
                      onPressed: () => context.push(Routes.parentBattery),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s4),
                  const LanguageEntry(parentMode: true),
                  const SizedBox(height: AppSpacing.s6),
                  const DeleteAllEntry(parentMode: true),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
