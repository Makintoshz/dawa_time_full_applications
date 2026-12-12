import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/utils/dose_time_format.dart';
import '../../../../localization/localization.dart';
import '../../../../routing/routing.dart';
import '../../../board/domain/entities/today_summary.dart';
import '../../../board/presentation/widgets/status_chip.dart';
import '../../../escalation/presentation/bloc/notification_permission_bloc.dart';
import '../../../escalation/presentation/widgets/notification_permission_hint.dart';
import '../../../pairing/domain/entities/parent_profile_summary.dart';
import '../bloc/parents_list_bloc.dart';

typedef OpenScanner = Future<ParentProfileSummary?> Function(
  BuildContext context,
);

typedef OpenParentDetail = Future<void> Function(
  BuildContext context,
  ParentProfileSummary parent,
);

class ParentsListPage extends StatelessWidget {
  const ParentsListPage({
    super.key,
    this.bloc,
    this.permissionBloc,
    this.openScanner,
    this.openDetail,
  });

  final ParentsListBloc? bloc;
  final NotificationPermissionBloc? permissionBloc;
  final OpenScanner? openScanner;
  final OpenParentDetail? openDetail;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ParentsListBloc>(
          create: (_) =>
              (bloc ?? sl<ParentsListBloc>())
                ..add(const ParentsListRequested()),
        ),
        BlocProvider<NotificationPermissionBloc>(
          create: (_) =>
              (permissionBloc ?? sl<NotificationPermissionBloc>())
                ..add(const NotificationPermissionChecked()),
        ),
      ],
      child: _ParentsListView(
        openScanner: openScanner ?? _pushScan,
        openDetail: openDetail ?? _pushDetail,
      ),
    );
  }

  static Future<ParentProfileSummary?> _pushScan(BuildContext context) =>
      context.push<ParentProfileSummary>(Routes.parentsScan);

  static Future<void> _pushDetail(
    BuildContext context,
    ParentProfileSummary parent,
  ) => context.push<void>(Routes.parentDetail(parent.id), extra: parent);
}

class _ParentsListView extends StatefulWidget {
  const _ParentsListView({required this.openScanner, required this.openDetail});

  final OpenScanner openScanner;
  final OpenParentDetail openDetail;

  @override
  State<_ParentsListView> createState() => _ParentsListViewState();
}

class _ParentsListViewState extends State<_ParentsListView> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () =>
          context.read<ParentsListBloc>().add(const ParentsListRefreshed()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _addParent(BuildContext context) async {
    final bloc = context.read<ParentsListBloc>();
    final permission = context.read<NotificationPermissionBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final linked = await widget.openScanner(context);
    bloc.add(const ParentsListRefreshed());
    if (linked != null) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.pairingLinked(linked.displayName))),
      );
      permission.add(const NotificationPermissionFirstLinked());
    }
  }

  Future<void> _openDetail(
    BuildContext context,
    ParentProfileSummary parent,
  ) async {
    final bloc = context.read<ParentsListBloc>();
    await widget.openDetail(context, parent);
    if (context.mounted) bloc.add(const ParentsListRefreshed());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.parentsListTitle),
        actions: [
          IconButton(
            key: const Key('parents_list_settings'),
            tooltip: l10n.settingsGearTooltip,
            constraints: const BoxConstraints(
              minWidth: AppSpacing.touchMin,
              minHeight: AppSpacing.touchMin,
            ),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(Routes.followerSettings),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: Column(
              children: [
                const NotificationPermissionHint(),
                Expanded(
                  child: BlocConsumer<ParentsListBloc, ParentsListState>(
                    listenWhen: (_, state) =>
                        state is ParentsListLoaded && state.unlinkFailed,
                    listener: (context, _) => ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(content: Text(l10n.unlinkFailed)),
                      ),
                    builder: (context, state) => switch (state) {
                      ParentsListLoading() => const _Skeleton(),
                      ParentsListFailed() => const _ListFailure(),
                      ParentsListLoaded(:final parents) when parents.isEmpty =>
                        _Empty(onAdd: () => _addParent(context)),
                      ParentsListLoaded(:final parents) => _List(
                        parents: parents,
                        onAdd: () => _addParent(context),
                        onOpen: (parent) => _openDetail(context, parent),
                      ),
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
        key: const Key('parents_list_skeleton'),
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < 3; i++) ...[
            Container(
              height: AppSpacing.s7 + AppSpacing.s4 * 2,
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
            Icons.qr_code_scanner,
            size: AppSpacing.s7 * 2,
            color: AppColors.primary,
          ),
          const SizedBox(height: AppSpacing.s5),
          Text(
            l10n.parentsListEmpty,
            key: const Key('parents_list_empty'),
            style: AppTypography.title,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s6),
          _AddParentButton(onPressed: onAdd),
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
    final bloc = context.read<ParentsListBloc>();
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () {
        final done = Completer<void>();
        bloc.add(ParentsListRefreshed(done: done));
        return done.future;
      },
      child: child,
    );
  }
}

class _List extends StatelessWidget {
  const _List({
    required this.parents,
    required this.onAdd,
    required this.onOpen,
  });

  final List<ParentProfileSummary> parents;
  final VoidCallback onAdd;
  final ValueChanged<ParentProfileSummary> onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: _PullToRefresh(
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              itemCount: parents.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.s3),
              itemBuilder: (context, index) => _ParentCard(
                parent: parents[index],
                onTap: () => onOpen(parents[index]),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: _AddParentButton(onPressed: onAdd),
        ),
      ],
    );
  }
}

class _ParentCard extends StatelessWidget {
  const _ParentCard({required this.parent, required this.onTap});

  final ParentProfileSummary parent;
  final VoidCallback onTap;

  Future<void> _confirmUnlink(BuildContext context) async {
    final bloc = context.read<ParentsListBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => UnlinkParentDialog(displayName: parent.displayName),
    );
    if (confirmed ?? false) bloc.add(ParentUnlinkRequested(parent.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final card = Container(
      key: Key('parent_card_${parent.id}'),
      constraints: const BoxConstraints(minHeight: AppSpacing.touchMin),
      padding: const EdgeInsets.all(AppSpacing.s4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(parent.displayName, style: AppTypography.title),
                if (parent.today case final today?) ...[
                  const SizedBox(height: AppSpacing.s1),
                  _TodayLine(parentId: parent.id, today: today),
                ],
              ],
            ),
          ),
          PopupMenuButton<_CardAction>(
            key: Key('parent_card_menu_${parent.id}'),
            tooltip: l10n.moreActions,
            icon: const Icon(Icons.more_vert, color: AppColors.inkSecondary),
            onSelected: (action) => switch (action) {
              _CardAction.unlink => _confirmUnlink(context),
            },
            itemBuilder: (_) => [
              PopupMenuItem<_CardAction>(
                key: Key('parent_unlink_${parent.id}'),
                value: _CardAction.unlink,
                child: Text(l10n.unlinkParent, style: AppTypography.body),
              ),
            ],
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      child: Material(
        color: AppColors.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.borderHairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('parent_card_open_${parent.id}'),
          onTap: onTap,
          child: card,
        ),
      ),
    );
  }
}

enum _CardAction { unlink }

class _TodayLine extends StatelessWidget {
  const _TodayLine({required this.parentId, required this.today});

  final String parentId;
  final TodaySummary today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final worst = today.worst;
    if (today.total == 0 || worst == null) {
      return Text(
        l10n.todayEmpty,
        key: Key('parent_card_today_$parentId'),
        style: AppTypography.body.copyWith(color: AppColors.inkSecondary),
      );
    }
    final locale = Localizations.localeOf(context);
    return Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          l10n.todayProgress(
            localizeDigits('${today.taken}', locale),
            localizeDigits('${today.total}', locale),
          ),
          key: Key('parent_card_today_$parentId'),
          style: AppTypography.body.copyWith(color: AppColors.inkPrimary),
        ),
        StatusChip(status: worst),
      ],
    );
  }
}

class UnlinkParentDialog extends StatelessWidget {
  const UnlinkParentDialog({super.key, required this.displayName});

  final String displayName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(
        l10n.unlinkConfirmTitle(displayName),
        style: AppTypography.title,
      ),
      content: Text(l10n.unlinkConfirmBody, style: AppTypography.body),
      actions: [
        TextButton(
          key: const Key('unlink_cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const Key('unlink_confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.inkOnPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.unlinkParent),
        ),
      ],
    );
  }
}

class _AddParentButton extends StatelessWidget {
  const _AddParentButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        key: const Key('parents_list_add_parent'),
        icon: const Icon(Icons.qr_code_scanner),
        label: Text(context.l10n.addParent),
        onPressed: onPressed,
      ),
    );
  }
}

class _ListFailure extends StatelessWidget {
  const _ListFailure();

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
            l10n.parentsListFailed,
            key: const Key('parents_list_failure'),
            style: AppTypography.body.copyWith(color: AppColors.inkPrimary),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        FilledButton(
          key: const Key('parents_list_retry'),
          onPressed: () =>
              context.read<ParentsListBloc>().add(const ParentsListRequested()),
          child: Text(l10n.retry),
        ),
      ],
    );
  }
}
