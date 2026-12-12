import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../localization/localization.dart';
import '../../domain/services/screen_awake.dart';
import '../bloc/qr_panel_bloc.dart';

class QrPanel extends StatefulWidget {
  const QrPanel({
    super.key,
    required this.onClaimed,
    this.onRevoked,
    this.notice,
    this.bloc,
    this.screenAwake,
  });

  final ValueChanged<String> onClaimed;

  final VoidCallback? onRevoked;

  final String? notice;

  final QrPanelBloc? bloc;
  final ScreenAwake? screenAwake;

  static const double qrSize = 260;

  @override
  State<QrPanel> createState() => _QrPanelState();
}

class _QrPanelState extends State<QrPanel> {
  late final ScreenAwake _screenAwake = widget.screenAwake ?? sl<ScreenAwake>();

  @override
  void initState() {
    super.initState();
    _screenAwake.enable();
  }

  @override
  void dispose() {
    _screenAwake.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<QrPanelBloc>(
      create: (_) =>
          (widget.bloc ?? sl<QrPanelBloc>())..add(const QrPanelStarted()),
      child: BlocListener<QrPanelBloc, QrPanelState>(
        listenWhen: (_, state) =>
            state is QrPanelClaimed ||
            (state is QrPanelFailed && state.revoked),
        listener: (context, state) {
          if (state is QrPanelClaimed) widget.onClaimed(state.profileId);
          if (state is QrPanelFailed && state.revoked) widget.onRevoked?.call();
        },
        child: _QrPanelView(notice: widget.notice),
      ),
    );
  }
}

class _QrPanelView extends StatefulWidget {
  const _QrPanelView({this.notice});

  final String? notice;

  @override
  State<_QrPanelView> createState() => _QrPanelViewState();
}

class _QrPanelViewState extends State<_QrPanelView> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
  }

  void _onLifecycle(AppLifecycleState lifecycle) {
    final bloc = context.read<QrPanelBloc>();
    switch (lifecycle) {
      case AppLifecycleState.resumed:
        bloc.add(const QrPanelResumed());
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        bloc.add(const QrPanelPaused());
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
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final notice = widget.notice;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.parentScreenMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notice != null) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                notice,
                key: const Key('qr_panel_notice'),
                style: AppTypography.parentBody.copyWith(
                  color: AppColors.inkSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
          ],
          Text(
            l10n.qrPanelTitle,
            style: AppTypography.parentTitle,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s3),
          Text(
            l10n.qrPanelHint,
            style: AppTypography.parentBody.copyWith(
              color: AppColors.inkSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s5),
          BlocBuilder<QrPanelBloc, QrPanelState>(
            builder: (context, state) => switch (state) {
              QrPanelShowing(:final code, :final refreshIn) => _QrCard(
                data: code.qrData,
                shortCode: code.shortCode,
                refreshIn: refreshIn,
              ),
              QrPanelFailed() => const _QrFailure(),
              QrPanelLoading() ||
              QrPanelClaimed() => _QrPlaceholder(label: l10n.loading),
            },
          ),
        ],
      ),
    );
  }
}

class _QrCard extends StatelessWidget {
  const _QrCard({
    required this.data,
    required this.shortCode,
    required this.refreshIn,
  });

  final String data;
  final String shortCode;
  final Duration refreshIn;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.s4),
          decoration: BoxDecoration(
            color: AppColors.surfaceRaised,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.borderHairline),
          ),
          child: PairingQrImage(
            data: data,
            semanticsLabel: l10n.qrPanelSemantics,
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        Semantics(
          label: l10n.qrPanelShortCodeSemantics(shortCode.split('').join(' ')),
          excludeSemantics: true,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '${shortCode.substring(0, 4)} ${shortCode.substring(4)}',
              key: const Key('qr_panel_short_code'),
              style: AppTypography.parentTitle.copyWith(
                letterSpacing: 4,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        Text(
          l10n.qrPanelCountdown(formatCountdown(refreshIn, l10n.localeName)),
          key: const Key('qr_panel_countdown'),
          style: AppTypography.parentBody,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class PairingQrImage extends StatelessWidget {
  const PairingQrImage({
    super.key,
    required this.data,
    required this.semanticsLabel,
  });

  final String data;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return QrImageView(
      data: data,
      size: QrPanel.qrSize,
      backgroundColor: AppColors.surfaceRaised,
      padding: EdgeInsets.zero,
      semanticsLabel: semanticsLabel,
    );
  }
}

String formatCountdown(Duration duration, String localeName) {
  final total = duration.isNegative ? 0 : duration.inSeconds;
  final minutes = NumberFormat('0', localeName).format(total ~/ 60);
  final seconds = NumberFormat('00', localeName).format(total % 60);
  return '$minutes:$seconds';
}

class _QrPlaceholder extends StatelessWidget {
  const _QrPlaceholder({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: QrPanel.qrSize + AppSpacing.s4 * 2,
      child: Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          semanticsLabel: label,
        ),
      ),
    );
  }
}

class _QrFailure extends StatelessWidget {
  const _QrFailure();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.qrPanelFailed,
            key: const Key('qr_panel_failure'),
            style: AppTypography.parentBody.copyWith(
              color: AppColors.inkPrimary,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        FilledButton(
          key: const Key('qr_panel_retry'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(AppSpacing.parentTouchMin),
            textStyle: AppTypography.parentBody,
          ),
          onPressed: () =>
              context.read<QrPanelBloc>().add(const QrPanelRetried()),
          child: Text(l10n.retry),
        ),
      ],
    );
  }
}
