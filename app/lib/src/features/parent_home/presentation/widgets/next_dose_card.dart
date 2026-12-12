import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/utils/dose_time_format.dart';
import '../../../../core/widgets/pill_placeholder.dart';
import '../../../../localization/localization.dart';
import '../../../alarms/domain/entities/parent_doses.dart';

class NextDoseCard extends StatelessWidget {
  const NextDoseCard({super.key, required this.doses});

  static const double _photoSize = AppSpacing.s7 * 2;

  final ParentDoses doses;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final next = doses.next;
    if (next == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s6),
        child: Text(
          l10n.parentHomeEmpty,
          key: const Key('parent_home_empty'),
          style: AppTypography.parentTitle.copyWith(
            color: AppColors.inkSecondary,
          ),
          textAlign: TextAlign.center,
        ),
      );
    }
    final names = next.slot.medicines
        .map((m) => m.name)
        .join(l10n.listSeparator);
    return Container(
      key: const Key('parent_next_dose'),
      padding: const EdgeInsets.all(AppSpacing.s5),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: _photo(context, doses.photoPathOf(next.slot))),
          const SizedBox(height: AppSpacing.s4),
          if (doses.nextIsLaterDay)
            Text(
              switch (doses.nextLaterDate) {
                final date? => formatDisplayDate(context, date.toDateTime()),
                null => l10n.nextDoseTomorrow,
              },
              key: const Key('parent_next_dose_tomorrow'),
              style: AppTypography.parentTitle.copyWith(
                color: AppColors.primary,
              ),
              textAlign: TextAlign.center,
            ),
          Text(
            l10n.nextDose(
              formatSlotTime(context, next.hour, next.minute),
              names,
            ),
            key: const Key('parent_next_dose_text'),
            style: AppTypography.parentDisplay,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _photo(BuildContext context, String? path) {
    if (path == null) {
      return const PillPlaceholder(
        key: Key('parent_next_dose_placeholder'),
        size: _photoSize,
      );
    }
    return Semantics(
      label: context.l10n.medicinePhotoLabel,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Image.file(
          File(path),
          key: const Key('parent_next_dose_photo'),
          width: _photoSize,
          height: _photoSize,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const PillPlaceholder(size: _photoSize),
        ),
      ),
    );
  }
}
