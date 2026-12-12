import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/alarm/announcer.dart';
import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/widgets/pill_placeholder.dart';
import '../../../../localization/localization.dart';
import '../../../../routing/routing.dart';
import '../../../medicines/domain/entities/medicine.dart';
import '../../domain/entities/alarm_slot.dart';
import '../bloc/alarm_bloc.dart';

class AlarmPage extends StatelessWidget {
  const AlarmPage({
    super.key,
    required this.slot,
    this.bloc,
    this.announcer = const SemanticsAnnouncer(),
  });

  final AlarmSlot slot;

  final AlarmBloc? bloc;
  final Announcer announcer;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AlarmBloc>(
      create: (_) =>
          (bloc ?? sl<AlarmBloc>(param1: slot))..add(const AlarmStarted()),
      child: _AlarmView(slot: slot, announcer: announcer),
    );
  }
}

class _AlarmView extends StatefulWidget {
  const _AlarmView({required this.slot, required this.announcer});

  final AlarmSlot slot;
  final Announcer announcer;

  @override
  State<_AlarmView> createState() => _AlarmViewState();
}

class _AlarmViewState extends State<_AlarmView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _announce());
  }

  void _announce() {
    if (!mounted) return;
    final l10n = context.l10n;
    final view = View.of(context);
    final direction = Directionality.of(context);
    for (final medicine in widget.slot.medicines) {
      widget.announcer.announce(
        view,
        l10n.alarmAnnounce(medicine.name, medicine.dose),
        direction,
      );
    }
  }

  void _close() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      GoRouter.maybeOf(context)?.go(Routes.parentHome);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: BlocListener<AlarmBloc, AlarmScreenState>(
        listenWhen: (_, state) => state.status == AlarmStatus.closed,
        listener: (_, _) => _close(),
        child: Scaffold(
          backgroundColor: AppColors.alarmSurface,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxContentWidth,
                ),
                child: BlocBuilder<AlarmBloc, AlarmScreenState>(
                  buildWhen: (a, b) =>
                      (a.status == AlarmStatus.done) !=
                      (b.status == AlarmStatus.done),
                  builder: (context, state) => state.status == AlarmStatus.done
                      ? const _AlarmDone()
                      : _AlarmRinging(slot: widget.slot),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AlarmRinging extends StatelessWidget {
  const _AlarmRinging({required this.slot});

  final AlarmSlot slot;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final confirmHeight = math.max(
      AppSpacing.parentTouchMin,
      MediaQuery.sizeOf(context).height * 0.2,
    );
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.parentScreenMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView.separated(
              key: const Key('alarm_medicines'),
              itemCount: slot.medicines.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.s5),
              itemBuilder: (context, index) {
                final medicine = slot.medicines[index];
                return _AlarmMedicineRow(
                  medicine: medicine,
                  photoPath: slot.photoPathOf(medicine),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.s5),
          SizedBox(
            height: confirmHeight,
            child: FilledButton(
              key: const Key('alarm_confirm'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.alarmConfirm,
                foregroundColor: AppColors.alarmConfirmInk,
                minimumSize: const Size.fromHeight(AppSpacing.parentTouchMin),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                textStyle: AppTypography.parentButton,
              ),
              onPressed: () =>
                  context.read<AlarmBloc>().add(const AlarmConfirmed()),
              child: Text(l10n.alarmConfirm, textAlign: TextAlign.center),
            ),
          ),
          TextButton(
            key: const Key('alarm_snooze'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.alarmInkSoft,
              minimumSize: const Size.fromHeight(AppSpacing.parentTouchMin),
              textStyle: AppTypography.parentBody,
            ),
            onPressed: () =>
                context.read<AlarmBloc>().add(const AlarmSnoozed()),
            child: Text(l10n.alarmSnooze, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

class _AlarmMedicineRow extends StatelessWidget {
  const _AlarmMedicineRow({required this.medicine, required this.photoPath});

  static const double _photoSize = AppSpacing.parentTouchMin;

  final Medicine medicine;
  final String? photoPath;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: Key('alarm_medicine_${medicine.id}'),
      children: [
        _photo(context),
        const SizedBox(width: AppSpacing.s4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                medicine.name,
                style: AppTypography.parentDisplay.copyWith(
                  color: AppColors.alarmInk,
                ),
              ),
              Text(
                medicine.dose,
                style: AppTypography.parentBody.copyWith(
                  color: AppColors.alarmInkSoft,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _photo(BuildContext context) {
    final path = photoPath;
    if (path == null) return const PillPlaceholder(size: _photoSize);
    return Semantics(
      label: context.l10n.medicinePhotoLabel,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Image.file(
          File(path),
          key: Key('alarm_photo_${medicine.id}'),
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

class _AlarmDone extends StatelessWidget {
  const _AlarmDone();

  static const double _checkSize = 120;

  @override
  Widget build(BuildContext context) {
    const check = Icon(
      Icons.check_circle_rounded,
      color: AppColors.alarmConfirm,
      size: _checkSize,
    );
    return Center(
      child: Column(
        key: const Key('alarm_done'),
        mainAxisSize: MainAxisSize.min,
        children: [
          if (MediaQuery.disableAnimationsOf(context))
            check
          else
            TweenAnimationBuilder<double>(
              key: const Key('alarm_check_animation'),
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutBack,
              builder: (_, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: check,
            ),
          const SizedBox(height: AppSpacing.s5),
          Text(
            context.l10n.alarmDone,
            style: AppTypography.parentDisplay.copyWith(
              color: AppColors.alarmInk,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
