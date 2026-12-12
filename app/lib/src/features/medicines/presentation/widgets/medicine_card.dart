import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/utils/dose_time_format.dart';
import '../../../../localization/localization.dart';
import '../../domain/entities/medicine.dart';
import 'medicine_photo_view.dart';

class MedicineCard extends StatelessWidget {
  const MedicineCard({
    super.key,
    required this.medicine,
    this.onTap,
    this.photoLoader,
  });

  final Medicine medicine;
  final VoidCallback? onTap;

  final MedicinePhotoLoader? photoLoader;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.borderHairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('medicine_card_${medicine.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MedicinePhotoView(medicine: medicine, loader: photoLoader),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            medicine.name,
                            style: AppTypography.title,
                          ),
                        ),
                        if (medicine.paused) ...[
                          const SizedBox(width: AppSpacing.s2),
                          const PausedBadge(),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s1),
                    Text(
                      medicine.dose,
                      style: AppTypography.body.copyWith(
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    Wrap(
                      spacing: AppSpacing.s2,
                      runSpacing: AppSpacing.s2,
                      children: [
                        for (final time in medicine.doseTimes)
                          DoseTimeChip(time: time),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PausedBadge extends StatelessWidget {
  const PausedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('medicine_paused_badge'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: AppColors.borderHairline,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        context.l10n.medicinePausedBadge,
        style: AppTypography.label.copyWith(color: AppColors.inkSecondary),
      ),
    );
  }
}

class DoseTimeChip extends StatelessWidget {
  const DoseTimeChip({super.key, required this.time});

  final String time;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceBase,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        formatDoseTime(context, time),
        style: AppTypography.label.copyWith(color: AppColors.inkPrimary),
      ),
    );
  }
}
