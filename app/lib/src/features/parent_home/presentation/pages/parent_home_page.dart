import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../localization/localization.dart';
import '../../../../routing/routing.dart';
import '../../../alarms/presentation/bloc/alarm_permission_bloc.dart';
import '../../../alarms/presentation/widgets/permission_step.dart';
import '../../../alarms/domain/entities/alarm_slot.dart';
import '../../../alarms/domain/entities/parent_doses.dart';
import '../../../battery/presentation/bloc/battery_first_run_bloc.dart';
import '../../../battery/presentation/widgets/battery_guidance.dart';
import '../../../onboarding/presentation/bloc/session_bloc.dart';
import '../../../onboarding/presentation/bloc/session_event.dart';
import '../../../pairing/presentation/bloc/parent_status_bloc.dart';
import '../../../pairing/presentation/widgets/qr_panel.dart';
import '../../../settings/presentation/bloc/start_over_cubit.dart';
import '../../../sync/presentation/bloc/parent_medicines_bloc.dart';
import '../bloc/parent_doses_bloc.dart';
import '../widgets/next_dose_card.dart';
import '../widgets/today_slot_row.dart';

class ParentHomePage extends StatelessWidget {
  const ParentHomePage({
    super.key,
    this.bloc,
    this.permissionBloc,
    this.batteryBloc,
  });

  final ParentStatusBloc? bloc;

  final AlarmPermissionBloc? permissionBloc;

  final BatteryFirstRunBloc? batteryBloc;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ParentStatusBloc>(
          create: (_) =>
              (bloc ?? sl<ParentStatusBloc>())
                ..add(const ParentStatusRequested()),
        ),
        BlocProvider<AlarmPermissionBloc>(
          create: (_) =>
              (permissionBloc ?? sl<AlarmPermissionBloc>())
                ..add(const AlarmPermissionsChecked()),
        ),
        BlocProvider<BatteryFirstRunBloc>(
          create: (_) =>
              (batteryBloc ?? sl<BatteryFirstRunBloc>())
                ..add(const BatteryFirstRunChecked()),
        ),
      ],
      child: const _ParentStatusLifecycle(child: _ParentArea()),
    );
  }
}

class _ParentStatusLifecycle extends StatefulWidget {
  const _ParentStatusLifecycle({required this.child});

  final Widget child;

  @override
  State<_ParentStatusLifecycle> createState() => _ParentStatusLifecycleState();
}

class _ParentStatusLifecycleState extends State<_ParentStatusLifecycle> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
  }

  void _onLifecycle(AppLifecycleState lifecycle) {
    final bloc = context.read<ParentStatusBloc>();
    switch (lifecycle) {
      case AppLifecycleState.resumed:
        bloc.add(const ParentStatusResumed());
        context.read<AlarmPermissionBloc>().add(
          const AlarmPermissionsChecked(),
        );
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        bloc.add(const ParentStatusPaused());
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ParentArea extends StatelessWidget {
  const _ParentArea();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ParentStatusBloc, ParentStatusState>(
      listenWhen: (_, state) =>
          state is ParentStatusUnpaired && (state.replaced || state.deleted),
      listener: (context, _) =>
          GoRouter.maybeOf(context)?.go(Routes.parentHome),
      builder: (context, state) => _PermissionGate(
        child: switch (state) {
          ParentStatusLoading() => const _ParentLoading(),
          ParentStatusUnpaired(:final replaced, :final deleted) =>
            _UnpairedView(replaced: replaced, deleted: deleted),
          ParentStatusPaired() => const _ParentHome(
            child: _BatteryGate(child: _ParentHomeView()),
          ),
        },
      ),
    );
  }
}

class _UnpairedView extends StatelessWidget {
  const _UnpairedView({required this.replaced, required this.deleted});

  final bool replaced;
  final bool deleted;

  Future<void> _confirmBack(BuildContext context) async {
    final cubit = context.read<StartOverCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _StartOverDialog(),
    );
    if (confirmed ?? false) await cubit.startOver();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocProvider<StartOverCubit>(
      create: (_) => sl<StartOverCubit>(),
      child: BlocConsumer<StartOverCubit, StartOverStatus>(
        listenWhen: (_, status) => status == StartOverStatus.done,
        listener: (context, _) =>
            context.read<SessionBloc>().add(const SessionCleared()),
        builder: (context, status) {
          final busy = status != StartOverStatus.idle;
          return PopScope<Object?>(
            canPop: !busy,
            child: Scaffold(
              body: SafeArea(
                child: Stack(
                  children: [
                    AbsorbPointer(
                      absorbing: busy,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s3,
                            ),
                            child: Row(
                              children: [
                                TextButton.icon(
                                  key: const Key('unpaired_back'),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size.square(
                                      AppSpacing.parentTouchMin,
                                    ),
                                    textStyle: AppTypography.parentBody,
                                    foregroundColor: AppColors.inkPrimary,
                                  ),
                                  icon: const Icon(
                                    Icons.arrow_back,
                                    size: AppSpacing.s6,
                                  ),
                                  label: Text(l10n.startOverBack),
                                  onPressed: () => _confirmBack(context),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: AppSpacing.maxContentWidth,
                                ),
                                child: QrPanel(
                                  key: ValueKey<(bool, bool)>((
                                    replaced,
                                    deleted,
                                  )),
                                  notice: replaced
                                      ? l10n.deviceReplacedNotice
                                      : deleted
                                      ? l10n.profileDeletedNotice
                                      : null,
                                  onClaimed: (profileId) => context
                                      .read<ParentStatusBloc>()
                                      .add(ParentPaired(profileId)),
                                  onRevoked: () => context
                                      .read<ParentStatusBloc>()
                                      .add(const ParentStatusRevoked()),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (busy)
                      Positioned.fill(
                        child: ColoredBox(
                          color: AppColors.surfaceBase.withValues(alpha: 0.7),
                          child: Center(
                            child: CircularProgressIndicator(
                              key: const Key('unpaired_back_progress'),
                              color: AppColors.primary,
                              semanticsLabel: l10n.loading,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StartOverDialog extends StatelessWidget {
  const _StartOverDialog();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const minSide = Size.square(AppSpacing.parentTouchMin);
    return AlertDialog(
      title: Text(l10n.startOverTitle, style: AppTypography.parentTitle),
      content: Text(l10n.startOverBody, style: AppTypography.parentBody),
      actionsOverflowDirection: VerticalDirection.up,
      actions: [
        TextButton(
          key: const Key('unpaired_back_cancel'),
          style: TextButton.styleFrom(
            minimumSize: minSide,
            textStyle: AppTypography.parentBody,
            foregroundColor: AppColors.inkPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('unpaired_back_confirm'),
          style: FilledButton.styleFrom(
            minimumSize: minSide,
            textStyle: AppTypography.parentBody,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.startOverConfirm),
        ),
      ],
    );
  }
}

class _PermissionGate extends StatelessWidget {
  const _PermissionGate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AlarmPermissionBloc, AlarmPermissionState>(
      builder: (context, state) => switch (state) {
        AlarmPermissionChecking() => const _ParentLoading(),
        AlarmPermissionMissing(:final missing) => PermissionStep(
          missing: missing,
        ),
        AlarmPermissionGranted() => child,
      },
    );
  }
}

class _ParentLoading extends StatelessWidget {
  const _ParentLoading();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          semanticsLabel: context.l10n.loading,
        ),
      ),
    );
  }
}

class _BatteryGate extends StatelessWidget {
  const _BatteryGate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BatteryFirstRunBloc, BatteryFirstRunState>(
      builder: (context, state) => switch (state.status) {
        BatteryFirstRunStatus.checking => const _ParentLoading(),
        BatteryFirstRunStatus.required => BatteryGuidance(
          onDone: () => context.read<BatteryFirstRunBloc>().add(
            const BatteryFirstRunDone(),
          ),
        ),
        BatteryFirstRunStatus.notRequired => child,
      },
    );
  }
}

class _ParentHome extends StatelessWidget {
  const _ParentHome({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ParentMedicinesBloc>(
          create: (_) =>
              sl<ParentMedicinesBloc>()..add(const ParentMedicinesStarted()),
        ),
        BlocProvider<ParentDosesBloc>(
          create: (_) => sl<ParentDosesBloc>()..add(const ParentDosesStarted()),
        ),
      ],
      child: MultiBlocListener(
        listeners: [
          BlocListener<ParentMedicinesBloc, ParentMedicinesState>(
            listenWhen: (_, state) => state is ParentMedicinesLoaded,
            listener: (context, _) => context.read<ParentDosesBloc>().add(
              const ParentDosesRefreshed(),
            ),
          ),
          BlocListener<ParentMedicinesBloc, ParentMedicinesState>(
            listenWhen: (_, state) => state is ParentMedicinesGone,
            listener: (context, _) => context.read<ParentStatusBloc>().add(
              const ParentProfileDeletedRemotely(),
            ),
          ),
        ],
        child: _ParentHomeLifecycle(child: child),
      ),
    );
  }
}

class _ParentHomeLifecycle extends StatefulWidget {
  const _ParentHomeLifecycle({required this.child});

  final Widget child;

  @override
  State<_ParentHomeLifecycle> createState() => _ParentHomeLifecycleState();
}

class _ParentHomeLifecycleState extends State<_ParentHomeLifecycle> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        context.read<ParentMedicinesBloc>().add(const ParentMedicinesResumed());
        context.read<ParentDosesBloc>().add(const ParentDosesRefreshed());
      },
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

class _ParentHomeView extends StatelessWidget {
  const _ParentHomeView();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.topEnd,
              child: IconButton(
                key: const Key('parent_home_settings'),
                tooltip: l10n.parentSettingsTitle,
                iconSize: AppSpacing.s6,
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.parentTouchMin,
                  minHeight: AppSpacing.parentTouchMin,
                ),
                color: AppColors.inkSecondary,
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => context.push(Routes.parentSettings),
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.maxContentWidth,
                  ),
                  child: BlocBuilder<ParentDosesBloc, ParentDosesState>(
                    builder: (context, state) => switch (state) {
                      ParentDosesLoading() => const SizedBox.shrink(),
                      ParentDosesLoaded(:final doses) => _ParentDosesView(
                        doses: doses,
                      ),
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParentDosesView extends StatelessWidget {
  const _ParentDosesView({required this.doses});

  final ParentDoses doses;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const Key('parent_home_doses'),
      padding: const EdgeInsets.all(AppSpacing.parentScreenMargin),
      children: [
        NextDoseCard(doses: doses),
        if (doses.today.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s6),
          Text(
            context.l10n.parentHomeRemainingTitle,
            key: const Key('parent_home_remaining_title'),
            style: AppTypography.parentTitle,
          ),
          for (final slot in doses.today) ...[
            const SizedBox(height: AppSpacing.s4),
            TodaySlotRow(
              homeSlot: slot,
              onLateTap: slot.past
                  ? () => context.push<void>(
                      Routes.parentAlarm,
                      extra: AlarmSlot.late(
                        slot: slot.slot,
                        photoPaths: doses.photoPaths,
                      ),
                    )
                  : null,
            ),
          ],
        ],
      ],
    );
  }
}
