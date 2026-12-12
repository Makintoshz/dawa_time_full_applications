import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../localization/localization.dart';
import '../../domain/entities/dose_status.dart';

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final DoseStatus status;

  static String word(AppLocalizations l10n, DoseStatus status) =>
      switch (status) {
        DoseStatus.taken => l10n.doseStatusTaken,
        DoseStatus.pending => l10n.doseStatusPending,
        DoseStatus.missed => l10n.doseStatusMissed,
        DoseStatus.takenLate => l10n.doseStatusTakenLate,
      };

  static IconData icon(DoseStatus status) => switch (status) {
    DoseStatus.taken || DoseStatus.takenLate => Icons.check,
    DoseStatus.pending => Icons.hourglass_top,
    DoseStatus.missed => Icons.close,
  };

  static (Color, Color) colors(DoseStatus status) => switch (status) {
    DoseStatus.taken ||
    DoseStatus.takenLate => (AppColors.statusTaken, AppColors.statusTakenBg),
    DoseStatus.pending => (AppColors.statusPending, AppColors.statusPendingBg),
    DoseStatus.missed => (AppColors.statusMissed, AppColors.statusMissedBg),
  };

  @override
  Widget build(BuildContext context) {
    final text = word(context.l10n, status);
    final (ink, background) = colors(status);
    return Semantics(
      container: true,
      label: text,
      excludeSemantics: true,
      child: Container(
        key: Key('status_chip_${status.apiValue}'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s3,
          vertical: AppSpacing.s1,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon(status), size: 18, color: ink),
            const SizedBox(width: AppSpacing.s1),
            Text(text, style: AppTypography.label.copyWith(color: ink)),
          ],
        ),
      ),
    );
  }
}
