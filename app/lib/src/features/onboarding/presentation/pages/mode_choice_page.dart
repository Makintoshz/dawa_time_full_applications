import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/di/injection.dart';
import '../../../../localization/localization.dart';
import '../../../settings/presentation/widgets/language_toggle.dart';
import '../../domain/entities/device_role.dart';
import '../bloc/mode_choice_bloc.dart';
import '../bloc/mode_choice_event.dart';
import '../bloc/mode_choice_state.dart';
import '../bloc/session_bloc.dart';
import '../bloc/session_event.dart';

class ModeChoicePage extends StatelessWidget {
  const ModeChoicePage({super.key, this.bloc});

  final ModeChoiceBloc? bloc;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ModeChoiceBloc>(
      create: (_) => bloc ?? sl<ModeChoiceBloc>(),
      child: BlocListener<ModeChoiceBloc, ModeChoiceState>(
        listenWhen: (_, state) => state is ModeChoiceSucceeded,
        listener: (context, state) {
          if (state is ModeChoiceSucceeded) {
            context.read<SessionBloc>().add(
              SessionRegistered(state.session.role),
            );
          }
        },
        child: const _ModeChoiceView(),
      ),
    );
  }
}

class _ModeChoiceView extends StatelessWidget {
  const _ModeChoiceView();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(
                top: AppSpacing.s3,
                start: AppSpacing.screenMargin,
                end: AppSpacing.screenMargin,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: BlocBuilder<ModeChoiceBloc, ModeChoiceState>(
                  builder: (context, state) => LanguageToggle(
                    enabled:
                        state is! ModeChoiceSubmitting &&
                        state is! ModeChoiceSucceeded,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.maxContentWidth,
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.screenMargin),
                    child: BlocBuilder<ModeChoiceBloc, ModeChoiceState>(
                      builder: (context, state) {
                        final busy =
                            state is ModeChoiceSubmitting ||
                            state is ModeChoiceSucceeded;
                        Future<void> choose(DeviceRole role) async {
                          final bloc = context.read<ModeChoiceBloc>();
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (_) => _ModeConfirmDialog(role: role),
                          );
                          if (confirmed ?? false) bloc.add(ModeChosen(role));
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.modeChoiceTitle,
                              style: AppTypography.headline,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.s3),
                            Text(
                              l10n.modeChoiceSubtitle,
                              style: AppTypography.body.copyWith(
                                color: AppColors.inkSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.s6),
                            FilledButton(
                              key: const Key('mode_choice_follower'),
                              onPressed: busy
                                  ? null
                                  : () => choose(DeviceRole.follower),
                              child: Text(l10n.modeChoiceFollower),
                            ),
                            const SizedBox(height: AppSpacing.s4),
                            OutlinedButton(
                              key: const Key('mode_choice_parent'),
                              onPressed: busy
                                  ? null
                                  : () => choose(DeviceRole.parent),
                              child: Text(l10n.modeChoiceParent),
                            ),
                            const SizedBox(height: AppSpacing.s5),
                            if (busy)
                              Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.primary,
                                  semanticsLabel: l10n.modeChoiceRegistering,
                                ),
                              ),
                            if (state is ModeChoiceFailed)
                              _RegistrationFailure(failure: state.failure),
                          ],
                        );
                      },
                    ),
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

class _ModeConfirmDialog extends StatelessWidget {
  const _ModeConfirmDialog({required this.role});

  final DeviceRole role;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const minSide = Size.square(AppSpacing.touchMin);
    return AlertDialog(
      title: Text(l10n.modeChoiceConfirmTitle, style: AppTypography.title),
      content: Text(
        role == DeviceRole.parent
            ? l10n.modeChoiceConfirmParent
            : l10n.modeChoiceConfirmFollower,
        key: const Key('mode_choice_confirm_body'),
        style: AppTypography.body,
      ),
      actionsOverflowDirection: VerticalDirection.up,
      actions: [
        TextButton(
          key: const Key('mode_choice_confirm_cancel'),
          style: TextButton.styleFrom(
            minimumSize: minSide,
            foregroundColor: AppColors.inkPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('mode_choice_confirm_ok'),
          style: FilledButton.styleFrom(minimumSize: minSide),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.modeChoiceConfirm),
        ),
      ],
    );
  }
}

class _RegistrationFailure extends StatelessWidget {
  const _RegistrationFailure({required this.failure});

  final Failure failure;

  String _message(AppLocalizations l10n) => switch (failure) {
    RateLimitFailure(:final retryAfter?) => l10n.registrationRateLimited(
      (retryAfter.inSeconds / 60).ceil().clamp(1, 60),
    ),
    RateLimitFailure() => l10n.registrationRateLimitedNoWait,
    _ => l10n.registrationFailed,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            _message(l10n),
            key: const Key('mode_choice_failure'),
            style: AppTypography.body.copyWith(color: AppColors.inkPrimary),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.s2),
        TextButton(
          key: const Key('mode_choice_retry'),
          onPressed: () =>
              context.read<ModeChoiceBloc>().add(const ModeChoiceRetried()),
          child: Text(l10n.retry),
        ),
      ],
    );
  }
}
