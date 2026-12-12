import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../localization/localization.dart';
import '../../domain/entities/pairing_code.dart';
import '../../domain/entities/parent_name.dart';
import '../../domain/entities/parent_profile_summary.dart';
import '../../domain/services/app_settings_opener.dart';
import '../bloc/claim_bloc.dart';
import '../widgets/scanner_view.dart';

class ScanPage extends StatelessWidget {
  const ScanPage({super.key, this.bloc, this.scanner, this.settingsOpener});

  final ClaimBloc? bloc;
  final ScannerViewBuilder? scanner;
  final AppSettingsOpener? settingsOpener;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ClaimBloc>(
      create: (_) => bloc ?? sl<ClaimBloc>(),
      child: BlocListener<ClaimBloc, ClaimState>(
        listenWhen: (_, state) => state is ClaimSucceeded,
        listener: (context, state) {
          if (state is ClaimSucceeded) {
            Navigator.of(context).pop<ParentProfileSummary>(state.profile);
          }
        },
        child: Scaffold(
          appBar: AppBar(title: Text(context.l10n.scanTitle)),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxContentWidth,
                ),
                child: BlocBuilder<ClaimBloc, ClaimState>(
                  builder: (context, state) => switch (state) {
                    ClaimScanning(:final notOurCode) => _Scanning(
                      scanner: scanner ?? mobileScannerView,
                      notOurCode: notOurCode,
                    ),
                    ClaimChecking() ||
                    ClaimClaiming() ||
                    ClaimSucceeded() => const _Busy(),
                    ClaimChoice(:final linkedParents) => _Choice(
                      linkedParents: linkedParents,
                    ),
                    ClaimNaming(:final error) => _NameForm(error: error),
                    ClaimFailed(:final reason) => _Failure(reason: reason),
                    ClaimCameraDenied() => _CameraDenied(
                      opener: settingsOpener ?? sl<AppSettingsOpener>(),
                    ),
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Scanning extends StatelessWidget {
  const _Scanning({required this.scanner, required this.notOurCode});

  final ScannerViewBuilder scanner;
  final bool notOurCode;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<ClaimBloc>();
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: ColoredBox(
                    color: AppColors.inkPrimary,
                    child: scanner(
                      context,
                      (raw) => bloc.add(CodeScanned(raw)),
                      () => bloc.add(const CameraDenied()),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (notOurCode) ...[
            const SizedBox(height: AppSpacing.s4),
            Semantics(
              liveRegion: true,
              child: Text(
                context.l10n.scanNotOurCode,
                key: const Key('scan_not_our_code'),
                style: AppTypography.body,
                textAlign: TextAlign.center,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.s4),
          const _TypeCodeButton(),
        ],
      ),
    );
  }
}

class _Busy extends StatelessWidget {
  const _Busy();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: CircularProgressIndicator(
        color: AppColors.primary,
        semanticsLabel: context.l10n.loading,
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.linkedParents});

  final List<ParentProfileSummary> linkedParents;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      children: [
        Text(
          l10n.claimChoiceTitle,
          style: AppTypography.headline,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s5),
        FilledButton(
          key: const Key('claim_new_parent'),
          onPressed: () =>
              context.read<ClaimBloc>().add(const NewParentChosen()),
          child: Text(l10n.claimNewParent),
        ),
        for (final parent in linkedParents) ...[
          const SizedBox(height: AppSpacing.s3),
          OutlinedButton(
            key: Key('claim_replace_${parent.id}'),
            onPressed: () =>
                context.read<ClaimBloc>().add(ReplaceDeviceChosen(parent)),
            child: Text(l10n.claimNewDeviceFor(parent.displayName)),
          ),
        ],
      ],
    );
  }
}

class _NameForm extends StatefulWidget {
  const _NameForm({required this.error});

  final ParentNameError? error;

  @override
  State<_NameForm> createState() => _NameFormState();
}

class _NameFormState extends State<_NameForm> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() =>
      context.read<ClaimBloc>().add(ParentNameSubmitted(_controller.text));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final errorText = switch (widget.error) {
      ParentNameError.required => l10n.parentNameRequired,
      ParentNameError.tooLong => l10n.parentNameTooLong,
      null => null,
    };
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      children: [
        Text(
          l10n.claimNewParent,
          style: AppTypography.headline,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s5),
        TextField(
          key: const Key('parent_name_field'),
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          style: AppTypography.body,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: l10n.parentNameLabel,
            errorText: errorText,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s5),
        FilledButton(
          key: const Key('parent_name_save'),
          onPressed: _submit,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.reason});

  final ClaimFailureReason reason;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            switch (reason) {
              ClaimFailureReason.invalidCode => l10n.pairingCodeInvalid,
              ClaimFailureReason.retryable => l10n.pairingFailed,
            },
            key: const Key('claim_failure'),
            style: AppTypography.body.copyWith(color: AppColors.inkPrimary),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        FilledButton(
          key: const Key('claim_retry'),
          onPressed: () => context.read<ClaimBloc>().add(const ClaimRetried()),
          child: Text(l10n.retry),
        ),
      ],
    );
  }
}

class _CameraDenied extends StatelessWidget {
  const _CameraDenied({required this.opener});

  final AppSettingsOpener opener;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      children: [
        Text(
          l10n.cameraDeniedReason,
          key: const Key('camera_denied_reason'),
          style: AppTypography.body,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.s4),
        FilledButton(
          key: const Key('camera_open_settings'),
          onPressed: opener.open,
          child: Text(l10n.openSettings),
        ),
        const SizedBox(height: AppSpacing.s4),
        const _TypeCodeButton(),
      ],
    );
  }
}

class _TypeCodeButton extends StatelessWidget {
  const _TypeCodeButton();

  Future<void> _type(BuildContext context) async {
    final bloc = context.read<ClaimBloc>();
    final digits = await showDialog<String>(
      context: context,
      builder: (_) => const _TypeCodeDialog(),
    );
    if (digits != null) bloc.add(CodeTyped(digits));
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: const Key('scan_type_code'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(AppSpacing.touchMin),
      ),
      icon: const Icon(Icons.dialpad),
      label: Text(context.l10n.scanTypeCode),
      onPressed: () => _type(context),
    );
  }
}

class _TypeCodeDialog extends StatefulWidget {
  const _TypeCodeDialog();

  @override
  State<_TypeCodeDialog> createState() => _TypeCodeDialogState();
}

class _TypeCodeDialogState extends State<_TypeCodeDialog> {
  final _controller = TextEditingController();

  bool get _complete => PairingCode.shortCodeShape.hasMatch(_controller.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_complete) Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.scanTypeCodeTitle, style: AppTypography.title),
      content: Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(
          key: const Key('scan_type_code_field'),
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 8,
          style: AppTypography.title.copyWith(letterSpacing: 4),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            helperText: l10n.scanTypeCodeHint,
            counterText: '',
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('scan_type_code_cancel'),
          style: TextButton.styleFrom(
            minimumSize: const Size.square(AppSpacing.touchMin),
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('scan_type_code_submit'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.square(AppSpacing.touchMin),
          ),
          onPressed: _complete ? _submit : null,
          child: Text(l10n.scanTypeCodeSubmit),
        ),
      ],
    );
  }
}
