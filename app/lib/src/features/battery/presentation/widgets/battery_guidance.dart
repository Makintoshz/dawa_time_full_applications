import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../localization/localization.dart';
import '../../domain/entities/phone_maker.dart';
import '../bloc/battery_guidance_bloc.dart';

class BatteryGuidance extends StatelessWidget {
  const BatteryGuidance({super.key, required this.onDone, this.bloc});

  final VoidCallback onDone;

  final BatteryGuidanceBloc? bloc;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<BatteryGuidanceBloc>(
      create: (_) =>
          (bloc ?? sl<BatteryGuidanceBloc>())
            ..add(const BatteryGuidanceOpened()),
      child: _BatteryGuidanceLifecycle(
        child: _BatteryGuidanceView(onDone: onDone),
      ),
    );
  }
}

class _BatteryGuidanceLifecycle extends StatefulWidget {
  const _BatteryGuidanceLifecycle({required this.child});

  final Widget child;

  @override
  State<_BatteryGuidanceLifecycle> createState() =>
      _BatteryGuidanceLifecycleState();
}

class _BatteryGuidanceLifecycleState extends State<_BatteryGuidanceLifecycle> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => context.read<BatteryGuidanceBloc>().add(
        const BatteryGuidanceRechecked(),
      ),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _BatteryGuidanceView extends StatelessWidget {
  const _BatteryGuidanceView({required this.onDone});

  final VoidCallback onDone;

  static const Size _buttonSize = Size.fromHeight(AppSpacing.parentTouchMin);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: BlocBuilder<BatteryGuidanceBloc, BatteryGuidanceState>(
              builder: (context, state) => ListView(
                key: const Key('battery_guidance'),
                padding: const EdgeInsets.all(AppSpacing.parentScreenMargin),
                children: [
                  Text(
                    l10n.batteryGuidanceTitle,
                    style: AppTypography.parentTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s6),
                  if (state.exempt)
                    Container(
                      key: const Key('battery_exemption_done'),
                      constraints: const BoxConstraints(
                        minHeight: AppSpacing.parentTouchMin,
                      ),
                      padding: const EdgeInsets.all(AppSpacing.s4),
                      decoration: BoxDecoration(
                        color: AppColors.statusTakenBg,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle,
                            color: AppColors.statusTaken,
                            size: AppSpacing.s6,
                          ),
                          const SizedBox(width: AppSpacing.s4),
                          Expanded(
                            child: Text(
                              '${l10n.batteryExemptionStep} — ${l10n.batteryStepDoneLabel}',
                              style: AppTypography.parentBody.copyWith(
                                color: AppColors.statusTaken,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    FilledButton(
                      key: const Key('battery_exemption'),
                      style: FilledButton.styleFrom(
                        minimumSize: _buttonSize,
                        textStyle: AppTypography.parentBody,
                      ),
                      onPressed: state.loading
                          ? null
                          : () => context.read<BatteryGuidanceBloc>().add(
                              const BatteryExemptionRequested(),
                            ),
                      child: Text(
                        l10n.batteryExemptionStep,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  const SizedBox(height: AppSpacing.s4),
                  OutlinedButton(
                    key: const Key('battery_settings'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: _buttonSize,
                      textStyle: AppTypography.parentBody,
                    ),
                    onPressed: () => context.read<BatteryGuidanceBloc>().add(
                      const BatteryAppSettingsRequested(),
                    ),
                    child: Text(
                      l10n.batterySettingsStep,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (state.maker case final maker?) ...[
                    const SizedBox(height: AppSpacing.s5),
                    Text(
                      _makerLine(l10n, maker),
                      key: const Key('battery_maker'),
                      style: AppTypography.parentBody,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s6),
                  FilledButton(
                    key: const Key('battery_done'),
                    style: FilledButton.styleFrom(
                      minimumSize: _buttonSize,
                      textStyle: AppTypography.parentButton,
                    ),
                    onPressed: onDone,
                    child: Text(l10n.batteryDone),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _makerLine(AppLocalizations l10n, PhoneMaker maker) =>
      switch (maker) {
        PhoneMaker.xiaomi => l10n.batteryMakerXiaomi,
        PhoneMaker.huawei => l10n.batteryMakerHuawei,
        PhoneMaker.samsung => l10n.batteryMakerSamsung,
        PhoneMaker.oppo => l10n.batteryMakerOppo,
        PhoneMaker.vivo => l10n.batteryMakerVivo,
      };
}
