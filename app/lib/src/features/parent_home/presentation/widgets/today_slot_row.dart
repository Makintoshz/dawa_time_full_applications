import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/utils/dose_time_format.dart';
import '../../../../localization/localization.dart';
import '../../../alarms/domain/entities/parent_doses.dart';
import '../../../../core/alarm/alarm_ring_id.dart';

class TodaySlotRow extends StatelessWidget {
  const TodaySlotRow({super.key, required this.homeSlot, this.onLateTap});

  final HomeSlot homeSlot;

  final VoidCallback? onLateTap;

  static Key keyOf(HomeSlot slot) =>
      Key('parent_slot_${utcIso(slot.slot.scheduledAt)}');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final past = homeSlot.past;
    final names = homeSlot.slot.medicines
        .map((m) => m.name)
        .join(l10n.listSeparator);
    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s3,
      ),
      child: Row(
        children: [
          Text(
            formatSlotTime(context, homeSlot.hour, homeSlot.minute),
            style: AppTypography.parentTitle.copyWith(
              color: past ? AppColors.statusPending : AppColors.inkPrimary,
            ),
          ),
          const SizedBox(width: AppSpacing.s4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(names, style: AppTypography.parentBody),
                if (past)
                  ExcludeSemantics(
                    child: Text(
                      l10n.parentHomeLateHint,
                      style: AppTypography.parentBody.copyWith(
                        color: AppColors.statusPending,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    final decoration = BoxDecoration(
      color: past ? AppColors.statusPendingBg : AppColors.surfaceRaised,
      borderRadius: BorderRadius.circular(AppRadius.md),
      border: Border.all(color: AppColors.borderHairline),
    );
    final box = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.parentTouchMin),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        heightFactor: 1,
        child: content,
      ),
    );
    if (!past) {
      return Container(
        key: keyOf(homeSlot),
        decoration: decoration,
        child: box,
      );
    }
    return Semantics(
      button: true,
      hint: l10n.parentHomeLateHint,
      child: Material(
        key: keyOf(homeSlot),
        color: decoration.color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.borderHairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onLateTap, child: box),
      ),
    );
  }
}
