import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../localization/localization.dart';
import '../../domain/entities/app_language.dart';
import '../bloc/language_cubit.dart';
import 'language_dialog.dart';

class LanguageEntry extends StatelessWidget {
  const LanguageEntry({super.key, required this.parentMode});

  final bool parentMode;

  Future<void> _pick(BuildContext context) async {
    final cubit = context.read<LanguageCubit>();
    final picked = await showDialog<AppLanguage>(
      context: context,
      builder: (_) =>
          LanguageDialog(selected: cubit.state, parentMode: parentMode),
    );
    if (picked != null) await cubit.select(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final current = languageLabel(
      context,
      context.watch<LanguageCubit>().state,
    );
    if (parentMode) {
      return FilledButton.icon(
        key: const Key('settings_language'),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSpacing.parentTouchMin),
          textStyle: AppTypography.parentBody,
        ),
        icon: const Icon(Icons.language, size: AppSpacing.s6),
        label: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.languageEntry),
            Text(
              current,
              key: const Key('settings_language_current'),
              style: AppTypography.label,
            ),
          ],
        ),
        onPressed: () => _pick(context),
      );
    }
    return ListTile(
      key: const Key('settings_language'),
      minTileHeight: AppSpacing.touchMin,
      leading: const Icon(Icons.language, color: AppColors.inkSecondary),
      title: Text(l10n.languageEntry, style: AppTypography.body),
      subtitle: Text(
        current,
        style: AppTypography.label.copyWith(color: AppColors.inkSecondary),
      ),
      onTap: () => _pick(context),
    );
  }
}
