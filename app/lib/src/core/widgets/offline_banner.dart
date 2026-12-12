import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../localization/localization.dart';
import '../constants/colors.dart';
import '../network/connectivity_bloc.dart';

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, this.forceShow = false});

  final bool forceShow;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConnectivityBloc, ConnectivityState>(
      builder: (context, state) => state.online && !forceShow
          ? const SizedBox.shrink()
          : Semantics(
              liveRegion: true,
              child: Container(
                key: const Key('offline_banner'),
                width: double.infinity,
                color: AppColors.inkPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s4,
                  vertical: AppSpacing.s2,
                ),
                child: Text(
                  context.l10n.offlineBanner,
                  style: AppTypography.label.copyWith(
                    color: AppColors.inkOnPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
    );
  }
}
