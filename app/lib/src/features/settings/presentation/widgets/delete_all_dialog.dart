import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../localization/localization.dart';

class DeleteAllDialog extends StatelessWidget {
  const DeleteAllDialog({super.key, required this.parentMode});

  final bool parentMode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final minSide = parentMode
        ? AppSpacing.parentTouchMin
        : AppSpacing.touchMin;
    final buttonText = parentMode
        ? AppTypography.parentBody
        : AppTypography.label;
    return AlertDialog(
      scrollable: true,
      title: Text(
        l10n.deleteAllEntry,
        style: parentMode ? AppTypography.parentTitle : AppTypography.title,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            parentMode ? l10n.deleteAllParentBody : l10n.deleteAllFollowerBody,
            key: const Key('delete_all_body'),
            style: parentMode ? AppTypography.parentBody : AppTypography.body,
          ),
          const SizedBox(height: AppSpacing.s3),
          Text(
            l10n.deleteAllStartOver,
            key: const Key('delete_all_start_over'),
            style: parentMode ? AppTypography.parentBody : AppTypography.body,
          ),
        ],
      ),
      actionsOverflowDirection: VerticalDirection.up,
      actions: [
        TextButton(
          key: const Key('delete_all_cancel'),
          style: TextButton.styleFrom(
            minimumSize: Size.square(minSide),
            textStyle: buttonText,
            foregroundColor: AppColors.inkPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('delete_all_confirm'),
          style: FilledButton.styleFrom(
            minimumSize: Size.square(minSide),
            textStyle: buttonText,
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.inkOnPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.deleteAllConfirm),
        ),
      ],
    );
  }
}
