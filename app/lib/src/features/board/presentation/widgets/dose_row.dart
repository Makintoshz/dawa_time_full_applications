import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/utils/dose_time_format.dart';
import '../../domain/entities/today_board.dart';
import 'board_thumb.dart';
import 'status_chip.dart';

class DoseRow extends StatelessWidget {
  const DoseRow({super.key, required this.dose, this.photoLoader});

  final BoardDose dose;
  final BoardPhotoLoader? photoLoader;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('dose_row_${dose.eventId}'),
      constraints: const BoxConstraints(minHeight: AppSpacing.touchMin),
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderHairline),
      ),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.s7 + AppSpacing.s2,
            ),
            child: Text(
              formatBoardTime(context, dose.time),
              key: Key('dose_row_time_${dose.eventId}'),
              style: AppTypography.title,
            ),
          ),
          const SizedBox(width: AppSpacing.s2),
          BoardThumb(
            key: ValueKey('thumb_${dose.eventId}'),
            medicineId: dose.medicineId,
            hasPhoto: dose.hasPhoto,
            loader: photoLoader,
          ),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dose.name,
                  style: AppTypography.body.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  dose.dose,
                  style: AppTypography.label.copyWith(
                    color: AppColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s2),
          StatusChip(status: dose.status),
        ],
      ),
    );
  }
}
