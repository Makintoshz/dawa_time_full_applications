import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/network/connectivity_bloc.dart';
import '../../../../core/network/connectivity_source.dart';
import '../../../../core/utils/dose_time_format.dart';
import '../../../../core/widgets/offline_banner.dart';
import '../../../../core/widgets/pill_placeholder.dart';
import '../../../../localization/localization.dart';
import '../../domain/entities/calendar_date.dart';
import '../../domain/entities/food_relation.dart';
import '../../domain/entities/medicine.dart';
import '../../domain/entities/medicine_draft.dart';
import '../../../pairing/domain/services/app_settings_opener.dart';
import '../../domain/services/photo_picker.dart';
import '../bloc/medicine_form_bloc.dart';
import '../models/medicine_form_result.dart';
import '../widgets/medicine_photo_view.dart';

typedef PickDoseTime = Future<TimeOfDay?> Function(BuildContext context);

typedef PickDate = Future<CalendarDate?> Function(
  BuildContext context,
  CalendarDate initial,
);

class MedicineFormPage extends StatelessWidget {
  const MedicineFormPage({
    super.key,
    required this.profileId,
    this.initial,
    this.bloc,
    this.pickTime,
    this.pickDate,
    this.photoPicker,
    this.settingsOpener,
    this.photoLoader,
    this.connectivity,
  });

  final String profileId;
  final Medicine? initial;

  final MedicineFormBloc? bloc;
  final PickDoseTime? pickTime;
  final PickDate? pickDate;
  final PhotoPicker? photoPicker;
  final AppSettingsOpener? settingsOpener;
  final MedicinePhotoLoader? photoLoader;
  final ConnectivitySource? connectivity;

  @override
  Widget build(BuildContext context) {
    final source = connectivity ?? sl<ConnectivitySource>();
    return MultiBlocProvider(
      providers: [
        BlocProvider<MedicineFormBloc>(
          create: (_) =>
              bloc ??
              MedicineFormBloc(
                save: sl(),
                uploadPhoto: sl(),
                setPaused: sl(),
                delete: sl(),
                connectivity: source,
                profileId: profileId,
                today: CalendarDate.fromDateTime(DateTime.now()),
                initial: initial,
              ),
        ),
        BlocProvider<ConnectivityBloc>(
          create: (_) => ConnectivityBloc(source: source),
        ),
      ],
      child: _MedicineFormView(
        isNew: initial == null,
        pickTime: pickTime ?? _defaultPickTime,
        pickDate: pickDate ?? _defaultPickDate,
        photoPicker: photoPicker ?? sl<PhotoPicker>(),
        settingsOpener: settingsOpener ?? sl<AppSettingsOpener>(),
        photoLoader: photoLoader,
      ),
    );
  }

  static Future<TimeOfDay?> _defaultPickTime(BuildContext context) =>
      showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 8, minute: 0),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
      );

  static Future<CalendarDate?> _defaultPickDate(
    BuildContext context,
    CalendarDate initial,
  ) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.toDateTime(),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    return picked == null ? null : CalendarDate.fromDateTime(picked);
  }
}

class _MedicineFormView extends StatelessWidget {
  const _MedicineFormView({
    required this.isNew,
    required this.pickTime,
    required this.pickDate,
    required this.photoPicker,
    required this.settingsOpener,
    required this.photoLoader,
  });

  final bool isNew;
  final PickDoseTime pickTime;
  final PickDate pickDate;
  final PhotoPicker photoPicker;
  final AppSettingsOpener settingsOpener;
  final MedicinePhotoLoader? photoLoader;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocListener<MedicineFormBloc, MedicineFormState>(
      listenWhen: (previous, state) => !previous.isTerminal && state.isTerminal,
      listener: (context, state) {
        final MedicineFormResult? result = switch (state.status) {
          MedicineFormStatus.saved => MedicineFormSaved(state.saved!),
          MedicineFormStatus.deleted => const MedicineFormDeleted(),
          MedicineFormStatus.linkLost => const MedicineFormLinkLost(),
          _ => null,
        };
        if (ModalRoute.of(context)?.isCurrent ?? false) {
          Navigator.of(context).pop<MedicineFormResult>(result);
        }
      },
      child: BlocSelector<MedicineFormBloc, MedicineFormState, Medicine?>(
        selector: (state) => state.isTerminal ? null : state.saved,
        builder: (context, saved) => PopScope<MedicineFormResult>(
          canPop: saved == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              Navigator.of(context)
                  .pop<MedicineFormResult>(MedicineFormSaved(saved!));
            }
          },
          child: _scaffold(context, l10n),
        ),
      ),
    );
  }

  Widget _scaffold(BuildContext context, AppLocalizations l10n) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          isNew ? l10n.medicineFormNewTitle : l10n.medicineFormEditTitle,
        ),
        actions: [if (!isNew) const _MedicineMenu()],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: BlocBuilder<MedicineFormBloc, MedicineFormState>(
              builder: (context, state) => Column(
                children: [
                  const OfflineBanner(),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(AppSpacing.screenMargin),
                      children: [
                        _PhotoField(
                          state: state,
                          picker: photoPicker,
                          settingsOpener: settingsOpener,
                          loader: photoLoader,
                        ),
                        const SizedBox(height: AppSpacing.s5),
                        _TextInput(
                          fieldKey: const Key('medicine_name'),
                          label: l10n.medicineNameLabel,
                          initialValue: state.draft.name,
                          error: _message(
                            l10n,
                            state.errorFor(MedicineField.name),
                          ),
                          onChanged: (v) => context
                              .read<MedicineFormBloc>()
                              .add(MedicineNameChanged(v)),
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        _TextInput(
                          fieldKey: const Key('medicine_dose'),
                          label: l10n.medicineDoseLabel,
                          hint: l10n.medicineDoseHint,
                          initialValue: state.draft.dose,
                          error: _message(
                            l10n,
                            state.errorFor(MedicineField.dose),
                          ),
                          onChanged: (v) => context
                              .read<MedicineFormBloc>()
                              .add(MedicineDoseChanged(v)),
                        ),
                        const SizedBox(height: AppSpacing.s5),
                        _TimesSection(state: state, pickTime: pickTime),
                        const SizedBox(height: AppSpacing.s5),
                        _FoodRelationSection(value: state.draft.foodRelation),
                        const SizedBox(height: AppSpacing.s5),
                        _DateRow(
                          keyName: 'medicine_start_date',
                          label: l10n.startDateLabel,
                          value: state.draft.startDate,
                          onTap: () async {
                            final bloc = context.read<MedicineFormBloc>();
                            final picked = await pickDate(
                              context,
                              state.draft.startDate,
                            );
                            if (picked != null) {
                              bloc.add(MedicineStartDateChanged(picked));
                            }
                          },
                        ),
                        const SizedBox(height: AppSpacing.s3),
                        _DateRow(
                          keyName: 'medicine_end_date',
                          label: l10n.endDateLabel,
                          value: state.draft.endDate,
                          error: _message(
                            l10n,
                            state.errorFor(MedicineField.endDate),
                          ),
                          onClear: state.draft.endDate == null
                              ? null
                              : () => context.read<MedicineFormBloc>().add(
                                  const MedicineEndDateChanged(null),
                                ),
                          onTap: () async {
                            final bloc = context.read<MedicineFormBloc>();
                            final picked = await pickDate(
                              context,
                              state.draft.endDate ?? state.draft.startDate,
                            );
                            if (picked != null) {
                              bloc.add(MedicineEndDateChanged(picked));
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  _SaveBar(state: state),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String? _message(AppLocalizations l10n, MedicineFieldError? error) =>
    switch (error) {
      null => null,
      MedicineFieldError.required => l10n.fieldRequired,
      MedicineFieldError.tooLong => l10n.fieldTooLong,
      MedicineFieldError.timesRequired => l10n.timesRequired,
      MedicineFieldError.timesTooMany => l10n.timesTooMany,
      MedicineFieldError.timesDuplicate => l10n.timesDuplicate,
      MedicineFieldError.endBeforeStart => l10n.endBeforeStart,
    };

class _TextInput extends StatelessWidget {
  const _TextInput({
    required this.fieldKey,
    required this.label,
    required this.initialValue,
    required this.onChanged,
    this.hint,
    this.error,
  });

  final Key fieldKey;
  final String label;
  final String? hint;
  final String initialValue;
  final String? error;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: fieldKey,
      initialValue: initialValue,
      style: AppTypography.body,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: error,
        errorStyle: AppTypography.label.copyWith(color: AppColors.danger),
        filled: true,
        fillColor: AppColors.surfaceRaised,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      onChanged: onChanged,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTypography.label.copyWith(color: AppColors.inkSecondary),
  );
}

class _TimesSection extends StatelessWidget {
  const _TimesSection({required this.state, required this.pickTime});

  final MedicineFormState state;
  final PickDoseTime pickTime;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final error = _message(l10n, state.errorFor(MedicineField.doseTimes));
    final times = state.draft.doseTimes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(l10n.medicineTimesLabel),
        const SizedBox(height: AppSpacing.s2),
        Wrap(
          spacing: AppSpacing.s2,
          runSpacing: AppSpacing.s2,
          children: [
            for (var i = 0; i < times.length; i++)
              InputChip(
                key: Key('medicine_time_$i'),
                label: Text(
                  formatDoseTime(context, times[i]),
                  style: AppTypography.label.copyWith(
                    color: AppColors.inkPrimary,
                  ),
                ),
                backgroundColor: AppColors.surfaceRaised,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  side: const BorderSide(color: AppColors.borderHairline),
                ),
                deleteButtonTooltipMessage: l10n.removeDoseTime,
                onDeleted: () => context.read<MedicineFormBloc>().add(
                  MedicineTimeRemoved(i),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s2),
        OutlinedButton.icon(
          key: const Key('medicine_add_time'),
          icon: const Icon(Icons.schedule),
          label: Text(l10n.addDoseTime),
          onPressed: () async {
            final bloc = context.read<MedicineFormBloc>();
            final picked = await pickTime(context);
            if (picked != null) {
              bloc.add(MedicineTimeAdded(doseTimeToApi(picked)));
            }
          },
        ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.s1),
          Text(
            error,
            key: const Key('medicine_times_error'),
            style: AppTypography.label.copyWith(color: AppColors.danger),
          ),
        ],
      ],
    );
  }
}

class _FoodRelationSection extends StatelessWidget {
  const _FoodRelationSection({required this.value});

  final FoodRelation value;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(l10n.foodRelationLabel),
        const SizedBox(height: AppSpacing.s2),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<FoodRelation>(
            key: const Key('medicine_food_relation'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: FoodRelation.before,
                label: Text(l10n.foodBefore),
              ),
              ButtonSegment(
                value: FoodRelation.after,
                label: Text(l10n.foodAfter),
              ),
              ButtonSegment(value: FoodRelation.any, label: Text(l10n.foodAny)),
            ],
            selected: {value},
            onSelectionChanged: (selected) => context
                .read<MedicineFormBloc>()
                .add(MedicineFoodRelationChanged(selected.first)),
          ),
        ),
      ],
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.keyName,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
    this.error,
  });

  final String keyName;
  final String label;
  final CalendarDate? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final date = value;
    final text = date == null
        ? ''
        : formatDisplayDate(context, date.toDateTime());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: AppColors.surfaceRaised,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            side: BorderSide(
              color: error == null
                  ? AppColors.borderHairline
                  : AppColors.danger,
            ),
          ),
          child: InkWell(
            key: Key(keyName),
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSpacing.touchMin),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.s4,
                  end: AppSpacing.s1,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SectionLabel(label),
                          if (text.isNotEmpty)
                            Text(text, style: AppTypography.body),
                        ],
                      ),
                    ),
                    if (onClear != null)
                      IconButton(
                        key: Key('${keyName}_clear'),
                        tooltip: MaterialLocalizations.of(context)
                            .deleteButtonTooltip,
                        icon: const Icon(
                          Icons.close,
                          color: AppColors.inkSecondary,
                        ),
                        onPressed: onClear,
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.all(AppSpacing.s3),
                        child: Icon(
                          Icons.calendar_today_outlined,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.s1),
          Text(
            error!,
            key: Key('${keyName}_error'),
            style: AppTypography.label.copyWith(color: AppColors.danger),
          ),
        ],
      ],
    );
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({required this.state});

  final MedicineFormState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final saving = state.status == MedicineFormStatus.saving;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state.photoUploadFailed) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.photoUploadFailed,
                key: const Key('medicine_photo_upload_failed'),
                style: AppTypography.body.copyWith(color: AppColors.inkPrimary),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: AppSpacing.s2),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('medicine_photo_retry'),
                onPressed: saving
                    ? null
                    : () => context.read<MedicineFormBloc>().add(
                        const MedicinePhotoUploadRetried(),
                      ),
                child: Text(l10n.retry),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          if (state.offlineBlocked || state.actionFailed) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                state.offlineBlocked
                    ? l10n.offlineEditBlocked
                    : l10n.medicineActionFailed,
                key: Key(
                  state.offlineBlocked
                      ? 'medicine_offline_blocked'
                      : 'medicine_action_failed',
                ),
                style: AppTypography.body.copyWith(color: AppColors.inkPrimary),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          if (state.status == MedicineFormStatus.failed) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.medicineSaveFailed,
                key: const Key('medicine_save_failed'),
                style: AppTypography.body.copyWith(color: AppColors.inkPrimary),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('medicine_save'),
              onPressed: saving
                  ? null
                  : () => context.read<MedicineFormBloc>().add(
                      const MedicineFormSubmitted(),
                    ),
              child: saving
                  ? SizedBox.square(
                      dimension: AppSpacing.s5,
                      child: CircularProgressIndicator(
                        color: AppColors.inkOnPrimary,
                        semanticsLabel: l10n.loading,
                      ),
                    )
                  : Text(
                      state.status == MedicineFormStatus.failed
                          ? l10n.retry
                          : l10n.save,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _MenuAction { togglePause, delete }

class _MedicineMenu extends StatelessWidget {
  const _MedicineMenu();

  Future<void> _confirmDelete(BuildContext context, Medicine medicine) async {
    final bloc = context.read<MedicineFormBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteMedicineDialog(name: medicine.name),
    );
    if (confirmed ?? false) bloc.add(const MedicineDeleteConfirmed());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocBuilder<MedicineFormBloc, MedicineFormState>(
      buildWhen: (previous, state) =>
          previous.medicine?.paused != state.medicine?.paused ||
          previous.status != state.status,
      builder: (context, state) {
        final medicine = state.medicine;
        return PopupMenuButton<_MenuAction>(
          key: const Key('medicine_menu'),
          tooltip: l10n.moreActions,
          enabled:
              medicine != null &&
              state.status != MedicineFormStatus.saving &&
              !state.isTerminal,
          icon: const Icon(Icons.more_vert),
          onSelected: (action) => switch (action) {
            _MenuAction.togglePause => context.read<MedicineFormBloc>().add(
              const MedicinePauseToggled(),
            ),
            _MenuAction.delete => _confirmDelete(context, medicine!),
          },
          itemBuilder: (_) => [
            PopupMenuItem<_MenuAction>(
              key: const Key('medicine_pause_toggle'),
              value: _MenuAction.togglePause,
              child: Text(
                (medicine?.paused ?? false)
                    ? l10n.medicineResume
                    : l10n.medicinePause,
                style: AppTypography.body,
              ),
            ),
            PopupMenuItem<_MenuAction>(
              key: const Key('medicine_delete'),
              value: _MenuAction.delete,
              child: Text(l10n.deleteMedicine, style: AppTypography.body),
            ),
          ],
        );
      },
    );
  }
}

class DeleteMedicineDialog extends StatelessWidget {
  const DeleteMedicineDialog({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(
        l10n.deleteMedicineConfirmTitle(name),
        style: AppTypography.title,
      ),
      content: Text(l10n.deleteMedicineConfirmBody, style: AppTypography.body),
      actions: [
        TextButton(
          key: const Key('delete_medicine_cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('delete_medicine_confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.inkOnPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.deleteMedicine),
        ),
      ],
    );
  }
}

enum _PhotoNotice { none, cameraDenied, unreadable }

class _PhotoField extends StatefulWidget {
  const _PhotoField({
    required this.state,
    required this.picker,
    required this.settingsOpener,
    required this.loader,
  });

  final MedicineFormState state;
  final PhotoPicker picker;
  final AppSettingsOpener settingsOpener;
  final MedicinePhotoLoader? loader;

  @override
  State<_PhotoField> createState() => _PhotoFieldState();
}

class _PhotoFieldState extends State<_PhotoField> {
  static const double _photoSize = AppSpacing.s7 * 2;

  _PhotoNotice _notice = _PhotoNotice.none;

  Future<void> _choose() async {
    final l10n = context.l10n;
    final bloc = context.read<MedicineFormBloc>();
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('photo_source_camera'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.photoFromCamera, style: AppTypography.body),
              onTap: () => Navigator.of(sheetContext).pop(PhotoSource.camera),
            ),
            ListTile(
              key: const Key('photo_source_gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.photoFromGallery, style: AppTypography.body),
              onTap: () => Navigator.of(sheetContext).pop(PhotoSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final result = await widget.picker.pick(source);
    if (!mounted) return;
    switch (result) {
      case PhotoPicked(:final jpeg):
        setState(() => _notice = _PhotoNotice.none);
        bloc.add(MedicinePhotoPicked(jpeg));
      case PhotoPickCancelled():
        break;
      case PhotoCameraDenied():
        setState(() => _notice = _PhotoNotice.cameraDenied);
      case PhotoUnreadable():
        setState(() => _notice = _PhotoNotice.unreadable);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = widget.state;
    final pending = state.pendingPhoto;
    final medicine = state.medicine;
    final hasPhoto = pending != null || medicine?.photoId != null;
    final Widget photo = pending != null
        ? MedicinePhotoImage(bytes: pending, size: _photoSize)
        : medicine != null
        ? MedicinePhotoView(
            medicine: medicine,
            size: _photoSize,
            loader: widget.loader,
          )
        : const PillPlaceholder(size: _photoSize);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(l10n.photoFieldLabel),
        const SizedBox(height: AppSpacing.s2),
        Material(
          color: AppColors.surfaceRaised,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            side: const BorderSide(color: AppColors.borderHairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const Key('medicine_photo_field'),
            onTap: state.status == MedicineFormStatus.saving ? null : _choose,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s3),
              child: Row(
                children: [
                  photo,
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(
                    child: Text(
                      hasPhoto ? l10n.photoChange : l10n.photoAdd,
                      style: AppTypography.label.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.add_a_photo_outlined,
                    color: AppColors.inkSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_notice == _PhotoNotice.cameraDenied) ...[
          const SizedBox(height: AppSpacing.s3),
          Text(
            l10n.photoCameraDeniedReason,
            key: const Key('photo_camera_denied_reason'),
            style: AppTypography.body.copyWith(color: AppColors.inkPrimary),
          ),
          const SizedBox(height: AppSpacing.s2),
          FilledButton(
            key: const Key('photo_open_settings'),
            onPressed: widget.settingsOpener.open,
            child: Text(l10n.openSettings),
          ),
        ],
        if (_notice == _PhotoNotice.unreadable) ...[
          const SizedBox(height: AppSpacing.s3),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.photoUnreadable,
              key: const Key('photo_unreadable'),
              style: AppTypography.body.copyWith(color: AppColors.inkPrimary),
            ),
          ),
        ],
      ],
    );
  }
}
