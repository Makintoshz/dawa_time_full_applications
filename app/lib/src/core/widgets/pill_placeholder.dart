import 'package:material_ui/material_ui.dart';

import '../../localization/localization.dart';
import '../constants/colors.dart';

class PillPlaceholder extends StatelessWidget {
  const PillPlaceholder({super.key, this.size = AppSpacing.s7});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.medicinePhotoPlaceholder,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Icon(
          Icons.medication_outlined,
          size: size * 0.55,
          color: AppColors.primary,
        ),
      ),
    );
  }
}
