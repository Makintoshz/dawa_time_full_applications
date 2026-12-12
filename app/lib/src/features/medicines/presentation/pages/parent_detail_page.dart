import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/network/connectivity_bloc.dart';
import '../../../../core/network/connectivity_source.dart';
import '../../../../core/widgets/offline_banner.dart';
import '../../../../localization/localization.dart';
import '../../../../routing/routing.dart';
import '../../../board/presentation/bloc/today_board_bloc.dart';
import '../../../board/presentation/widgets/board_thumb.dart';
import '../../../board/presentation/widgets/today_board_view.dart';
import '../../domain/entities/medicine.dart';
import '../bloc/medicines_list_bloc.dart';
import '../models/medicine_form_result.dart';
import '../widgets/medicine_card.dart';

typedef OpenMedicineForm = Future<MedicineFormResult?> Function(
  BuildContext context,
  Medicine? initial,
);

typedef OnLinkLost = void Function(BuildContext context);

class ParentDetailPage extends StatelessWidget {
  const ParentDetailPage({
    super.key,
    required this.profileId,
    required this.displayName,
    this.bloc,
    this.boardBloc,
    this.boardPhotoLoader,
    this.openForm,
    this.connectivity,
    this.onLinkLost,
  });

  final String profileId;
  final String displayName;

  final MedicinesListBloc? bloc;
  final TodayBoardBloc? boardBloc;
  final BoardPhotoLoader? boardPhotoLoader;
  final OpenMedicineForm? openForm;
  final ConnectivitySource? connectivity;
  final OnLinkLost? onLinkLost;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<MedicinesListBloc>(
          create: (_) =>
              (bloc ?? sl<MedicinesListBloc>(param1: profileId))
                ..add(const MedicinesListRequested()),
        ),
        BlocProvider<TodayBoardBloc>(
          create: (_) =>
              (boardBloc ?? sl<TodayBoardBloc>(param1: profileId))
                ..add(const TodayBoardRequested()),
        ),
        BlocProvider<ConnectivityBloc>(
          create: (_) => ConnectivityBloc(
            source: connectivity ?? sl<ConnectivitySource>(),
          ),
        ),
      ],
      child: _ParentDetailView(
        displayName: displayName,
        openForm: openForm ?? _pushForm(profileId),
        onLinkLost: onLinkLost ?? _popDetail,
        boardPhotoLoader: boardPhotoLoader,
      ),
    );
  }

  static void _popDetail(BuildContext context) {
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
  }

  static OpenMedicineForm _pushForm(String profileId) =>
      (context, initial) => context.push<MedicineFormResult>(
        initial == null
            ? Routes.medicineNew(profileId)
            : Routes.medicineEdit(profileId, initial.id),
        extra: initial,
      );
}

enum _Segment { today, medicines }

class _ParentDetailView extends StatefulWidget {
  const _ParentDetailView({
    required this.displayName,
    required this.openForm,
    required this.onLinkLost,
    required this.boardPhotoLoader,
  });

  final String displayName;
  final OpenMedicineForm openForm;
  final OnLinkLost onLinkLost;
  final BoardPhotoLoader? boardPhotoLoader;

  @override
  State<_ParentDetailView> createState() => _ParentDetailViewState();
}

class _ParentDetailViewState extends State<_ParentDetailView> {
  _Segment _segment = _Segment.today;
  bool _linkLost = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () =>
          context.read<TodayBoardBloc>().add(const TodayBoardRefreshed()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _leave(BuildContext context) {
    if (_linkLost) return;
    _linkLost = true;
    widget.onLinkLost(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.displayName, key: const Key('parent_detail_title')),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: MultiBlocListener(
              listeners: [
                BlocListener<MedicinesListBloc, MedicinesListState>(
                  listenWhen: (previous, state) =>
                      previous is! MedicinesListLinkLost &&
                      state is MedicinesListLinkLost,
                  listener: (context, _) => _leave(context),
                ),
                BlocListener<TodayBoardBloc, TodayBoardState>(
                  listenWhen: (previous, state) =>
                      previous is! TodayBoardLinkLost &&
                      state is TodayBoardLinkLost,
                  listener: (context, _) => _leave(context),
                ),
              ],
              child: Column(
                children: [
                  BlocBuilder<TodayBoardBloc, TodayBoardState>(
                    builder: (context, state) => OfflineBanner(
                      forceShow:
                          _segment == _Segment.today &&
                          switch (state) {
                            TodayBoardLoaded(:final offline) => offline,
                            TodayBoardFailed(:final network) => network,
                            _ => false,
                          },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenMargin,
                      AppSpacing.s2,
                      AppSpacing.screenMargin,
                      0,
                    ),
                    child: _SegmentControl(
                      selected: _segment,
                      onChanged: (segment) =>
                          setState(() => _segment = segment),
                    ),
                  ),
                  Expanded(
                    child: switch (_segment) {
                      _Segment.today => TodayBoardView(
                        photoLoader: widget.boardPhotoLoader,
                      ),
                      _Segment.medicines => _MedicinesSegment(
                        openForm: widget.openForm,
                        onLinkLost: _leave,
                      ),
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentControl extends StatelessWidget {
  const _SegmentControl({required this.selected, required this.onChanged});

  final _Segment selected;
  final ValueChanged<_Segment> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SegmentedButton<_Segment>(
      key: const Key('parent_detail_segments'),
      expandedInsets: EdgeInsets.zero,
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: _Segment.today,
          label: Text(l10n.todaySegment, key: const Key('segment_today')),
        ),
        ButtonSegment(
          value: _Segment.medicines,
          label: Text(l10n.medicinesTitle, key: const Key('segment_medicines')),
        ),
      ],
      selected: {selected},
      onSelectionChanged: (selection) => onChanged(selection.first),
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(AppSpacing.touchMin, AppSpacing.touchMin),
        tapTargetSize: MaterialTapTargetSize.padded,
        textStyle: AppTypography.label,
        foregroundColor: AppColors.inkPrimary,
        selectedForegroundColor: AppColors.primary,
        selectedBackgroundColor: AppColors.primarySoft,
        side: const BorderSide(color: AppColors.borderHairline),
      ),
    );
  }
}

class _MedicinesSegment extends StatelessWidget {
  const _MedicinesSegment({required this.openForm, required this.onLinkLost});

  final OpenMedicineForm openForm;
  final OnLinkLost onLinkLost;

  Future<void> _open(BuildContext context, Medicine? initial) async {
    final bloc = context.read<MedicinesListBloc>();
    final result = await openForm(context, initial);
    if (!context.mounted) return;
    switch (result) {
      case MedicineFormSaved() || MedicineFormDeleted():
        bloc.add(const MedicinesListRefreshed());
      case MedicineFormLinkLost():
        onLinkLost(context);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MedicinesListBloc, MedicinesListState>(
      builder: (context, state) => switch (state) {
        MedicinesListLoading() || MedicinesListLinkLost() => const _Skeleton(),
        MedicinesListFailed() => const _LoadFailure(),
        MedicinesListLoaded(:final medicines) when medicines.isEmpty => _Empty(
          onAdd: () => _open(context, null),
        ),
        MedicinesListLoaded(:final medicines) => _List(
          medicines: medicines,
          onAdd: () => _open(context, null),
          onEdit: (medicine) => _open(context, medicine),
        ),
      },
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.loading,
      child: ListView(
        key: const Key('medicines_skeleton'),
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < 3; i++) ...[
            Container(
              height: AppSpacing.s7 * 2,
              decoration: BoxDecoration(
                color: AppColors.borderHairline,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
        ],
      ),
    );
  }
}

class _PullToRefresh extends StatelessWidget {
  const _PullToRefresh({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<MedicinesListBloc>();
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () {
        final done = Completer<void>();
        bloc.add(MedicinesListRefreshed(done: done));
        return done.future;
      },
      child: child,
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _PullToRefresh(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        children: [
          const SizedBox(height: AppSpacing.s7),
          const Icon(
            Icons.medication_outlined,
            size: AppSpacing.s7 * 2,
            color: AppColors.inkSecondary,
          ),
          const SizedBox(height: AppSpacing.s5),
          Text(
            l10n.medicinesEmpty,
            key: const Key('medicines_empty'),
            style: AppTypography.title,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s6),
          _AddMedicineButton(onPressed: onAdd),
        ],
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({
    required this.medicines,
    required this.onAdd,
    required this.onEdit,
  });

  final List<Medicine> medicines;
  final VoidCallback onAdd;
  final ValueChanged<Medicine> onEdit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: _PullToRefresh(
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              itemCount: medicines.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.s3),
              itemBuilder: (context, index) => MedicineCard(
                medicine: medicines[index],
                onTap: () => onEdit(medicines[index]),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: _AddMedicineButton(onPressed: onAdd),
        ),
      ],
    );
  }
}

class _AddMedicineButton extends StatelessWidget {
  const _AddMedicineButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        key: const Key('medicines_add'),
        icon: const Icon(Icons.add),
        label: Text(context.l10n.addMedicine),
        onPressed: onPressed,
      ),
    );
  }
}

class _LoadFailure extends StatelessWidget {
  const _LoadFailure();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      children: [
        const SizedBox(height: AppSpacing.s7),
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.medicinesLoadFailed,
            key: const Key('medicines_failure'),
            style: AppTypography.body.copyWith(color: AppColors.inkPrimary),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        FilledButton(
          key: const Key('medicines_retry'),
          onPressed: () => context.read<MedicinesListBloc>().add(
            const MedicinesListRequested(),
          ),
          child: Text(l10n.retry),
        ),
      ],
    );
  }
}
