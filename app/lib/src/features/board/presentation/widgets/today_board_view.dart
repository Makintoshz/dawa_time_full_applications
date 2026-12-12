import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../localization/localization.dart';
import '../../domain/entities/today_board.dart';
import '../bloc/today_board_bloc.dart';
import 'board_thumb.dart';
import 'dose_row.dart';

class TodayBoardView extends StatelessWidget {
  const TodayBoardView({super.key, this.photoLoader});

  final BoardPhotoLoader? photoLoader;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TodayBoardBloc, TodayBoardState>(
      builder: (context, state) => switch (state) {
        TodayBoardLoading() || TodayBoardLinkLost() => const _Skeleton(),
        TodayBoardFailed() => const _LoadFailure(),
        TodayBoardLoaded(:final board) when board.doses.isEmpty =>
          const _Empty(),
        TodayBoardLoaded(:final board) => _Rows(
          board: board,
          photoLoader: photoLoader,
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
        key: const Key('board_skeleton'),
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < 3; i++) ...[
            Container(
              height: AppSpacing.s7 + AppSpacing.s3 * 2,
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
    final bloc = context.read<TodayBoardBloc>();
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () {
        final done = Completer<void>();
        bloc.add(TodayBoardRefreshed(done: done));
        return done.future;
      },
      child: child,
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return _PullToRefresh(
      child: ListView(
        key: const Key('board_list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        children: [
          const SizedBox(height: AppSpacing.s7),
          const Icon(
            Icons.event_available_outlined,
            size: AppSpacing.s7 * 2,
            color: AppColors.inkSecondary,
          ),
          const SizedBox(height: AppSpacing.s5),
          Text(
            context.l10n.todayEmpty,
            key: const Key('board_empty'),
            style: AppTypography.title,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows({required this.board, required this.photoLoader});

  final TodayBoard board;
  final BoardPhotoLoader? photoLoader;

  @override
  Widget build(BuildContext context) {
    return _PullToRefresh(
      child: ListView.separated(
        key: const Key('board_list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        itemCount: board.doses.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.s3),
        itemBuilder: (context, index) => DoseRow(
          key: ValueKey(board.doses[index].eventId),
          dose: board.doses[index],
          photoLoader: photoLoader,
        ),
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
            l10n.todayLoadFailed,
            key: const Key('board_failure'),
            style: AppTypography.body.copyWith(color: AppColors.inkPrimary),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        FilledButton(
          key: const Key('board_retry'),
          onPressed: () =>
              context.read<TodayBoardBloc>().add(const TodayBoardRequested()),
          child: Text(l10n.retry),
        ),
      ],
    );
  }
}
