import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../localization/localization.dart';
import '../../../../routing/routing.dart';
import '../../../onboarding/domain/entities/device_role.dart';
import '../bloc/delete_all_bloc.dart';
import '../widgets/delete_all_scope.dart';
import '../widgets/language_entry.dart';

class FollowerSettingsPage extends StatelessWidget {
  const FollowerSettingsPage({super.key, this.deleteAllBloc});

  final DeleteAllBloc? deleteAllBloc;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DeleteAllScope(
      role: DeviceRole.follower,
      bloc: deleteAllBloc,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.followerSettingsTitle)),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.screenMargin,
                ),
                children: [
                  const LanguageEntry(parentMode: false),
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.screenMargin),
                    child: DeleteAllEntry(parentMode: false),
                  ),
                  ListTile(
                    key: const Key('settings_about'),
                    minTileHeight: AppSpacing.touchMin,
                    leading: const Icon(
                      Icons.info_outline,
                      color: AppColors.inkSecondary,
                    ),
                    title: Text(l10n.aboutEntry, style: AppTypography.body),
                    onTap: () => context.push(Routes.followerAbout),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
