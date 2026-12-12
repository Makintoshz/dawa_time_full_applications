import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../localization/localization.dart';
import '../../domain/entities/app_language.dart';
import '../bloc/language_cubit.dart';

class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key, required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stored = context.watch<LanguageCubit>().state;
    final current = stored == AppLanguage.device
        ? (Localizations.localeOf(context).languageCode == 'ar'
              ? AppLanguage.ar
              : AppLanguage.en)
        : stored;
    return SegmentedButton<AppLanguage>(
      key: const Key('language_toggle'),
      segments: [
        ButtonSegment(
          value: AppLanguage.ar,
          label: Text(
            l10n.languageArabic,
            key: const Key('language_toggle_ar'),
          ),
        ),
        ButtonSegment(
          value: AppLanguage.en,
          label: Text(
            l10n.languageEnglish,
            key: const Key('language_toggle_en'),
          ),
        ),
      ],
      selected: {current},
      showSelectedIcon: false,
      onSelectionChanged: enabled
          ? (picked) => context.read<LanguageCubit>().select(picked.first)
          : null,
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(AppSpacing.touchMin * 2, AppSpacing.touchMin),
        textStyle: AppTypography.label,
        backgroundColor: AppColors.surfaceRaised,
        foregroundColor: AppColors.inkSecondary,
        selectedBackgroundColor: AppColors.primarySoft,
        selectedForegroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.borderHairline),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
    );
  }
}
