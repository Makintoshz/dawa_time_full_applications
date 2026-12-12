import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../localization/localization.dart';
import '../../domain/entities/app_language.dart';

String languageLabel(BuildContext context, AppLanguage language) =>
    switch (language) {
      AppLanguage.device => context.l10n.languageDevice,
      AppLanguage.ar => context.l10n.languageArabic,
      AppLanguage.en => context.l10n.languageEnglish,
    };

class LanguageDialog extends StatelessWidget {
  const LanguageDialog({
    super.key,
    required this.selected,
    required this.parentMode,
  });

  final AppLanguage selected;
  final bool parentMode;

  @override
  Widget build(BuildContext context) {
    final style = parentMode ? AppTypography.parentBody : AppTypography.body;
    return SimpleDialog(
      title: Text(
        context.l10n.languageEntry,
        style: parentMode ? AppTypography.parentTitle : AppTypography.title,
      ),
      children: [
        for (final language in AppLanguage.values)
          Semantics(
            selected: language == selected,
            inMutuallyExclusiveGroup: true,
            child: InkWell(
              key: Key('language_option_${language.wireName}'),
              onTap: () => Navigator.of(context).pop(language),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: parentMode
                      ? AppSpacing.parentTouchMin
                      : AppSpacing.touchMin,
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.s5,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        language == selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        key: language == selected
                            ? Key('language_selected_${language.wireName}')
                            : null,
                        color: language == selected
                            ? AppColors.primary
                            : AppColors.inkSecondary,
                        size: parentMode ? AppSpacing.s6 : AppSpacing.s5,
                      ),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(
                        child: Text(
                          languageLabel(context, language),
                          style: style,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
