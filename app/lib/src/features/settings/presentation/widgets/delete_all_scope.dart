import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../localization/localization.dart';
import '../../../onboarding/domain/entities/device_role.dart';
import '../../../onboarding/presentation/bloc/session_bloc.dart';
import '../../../onboarding/presentation/bloc/session_event.dart';
import '../bloc/delete_all_bloc.dart';
import '../bloc/language_cubit.dart';
import 'delete_all_dialog.dart';

class DeleteAllScope extends StatelessWidget {
  const DeleteAllScope({
    super.key,
    required this.role,
    required this.child,
    this.bloc,
  });

  final DeviceRole role;
  final Widget child;

  final DeleteAllBloc? bloc;

  @override
  Widget build(BuildContext context) {
    final consumer = BlocConsumer<DeleteAllBloc, DeleteAllState>(
      listenWhen: (previous, current) =>
          current.status == DeleteAllStatus.done &&
          previous.status != DeleteAllStatus.done,
      listener: (context, _) {
        context.read<LanguageCubit>().resetToDevice();
        context.read<SessionBloc>().add(const SessionCleared());
      },
      builder: (context, state) => PopScope<Object?>(
        key: const Key('delete_all_pop_scope'),
        canPop: !state.busy,
        child: Stack(
          children: [
            AbsorbPointer(
              key: const Key('delete_all_absorb'),
              absorbing: state.busy,
              child: child,
            ),
            if (state.busy)
              Positioned.fill(
                child: ColoredBox(
                  color: AppColors.surfaceBase.withValues(alpha: 0.7),
                  child: Center(
                    child: CircularProgressIndicator(
                      key: const Key('delete_all_progress'),
                      color: AppColors.primary,
                      semanticsLabel: context.l10n.loading,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final injected = bloc;
    if (injected != null) {
      return BlocProvider<DeleteAllBloc>.value(
        value: injected,
        child: consumer,
      );
    }
    return BlocProvider<DeleteAllBloc>(
      create: (_) => sl<DeleteAllBloc>(param1: role),
      child: consumer,
    );
  }
}

class DeleteAllEntry extends StatelessWidget {
  const DeleteAllEntry({super.key, required this.parentMode});

  final bool parentMode;

  Future<void> _confirm(BuildContext context) async {
    final bloc = context.read<DeleteAllBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteAllDialog(parentMode: parentMode),
    );
    if (confirmed ?? false) bloc.add(const DeleteAllConfirmed());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final minHeight = parentMode
        ? AppSpacing.parentTouchMin
        : AppSpacing.touchMin;
    final textStyle = parentMode
        ? AppTypography.parentBody
        : AppTypography.label;
    final messageStyle =
        (parentMode ? AppTypography.parentBody : AppTypography.body).copyWith(
          color: AppColors.inkPrimary,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.icon(
          key: const Key('delete_all_entry'),
          style: FilledButton.styleFrom(
            minimumSize: Size.fromHeight(minHeight),
            textStyle: textStyle,
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.inkOnPrimary,
          ),
          icon: Icon(
            Icons.delete_forever_outlined,
            size: parentMode ? AppSpacing.s6 : null,
          ),
          label: Text(l10n.deleteAllEntry),
          onPressed: () => _confirm(context),
        ),
        BlocBuilder<DeleteAllBloc, DeleteAllState>(
          builder: (context, state) => switch (state.status) {
            DeleteAllStatus.offline => Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s3),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l10n.deleteAllOffline,
                  key: const Key('delete_all_offline'),
                  style: messageStyle,
                ),
              ),
            ),
            DeleteAllStatus.failed => Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      l10n.deleteAllFailed,
                      key: const Key('delete_all_failed'),
                      style: messageStyle,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  OutlinedButton(
                    key: const Key('delete_all_retry'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size.fromHeight(minHeight),
                      textStyle: textStyle,
                      foregroundColor: AppColors.inkPrimary,
                    ),
                    onPressed: () => context.read<DeleteAllBloc>().add(
                      const DeleteAllConfirmed(),
                    ),
                    child: Text(l10n.retry),
                  ),
                ],
              ),
            ),
            _ => const SizedBox.shrink(),
          },
        ),
      ],
    );
  }
}
