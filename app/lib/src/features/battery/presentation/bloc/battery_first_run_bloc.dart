import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/alarm/platform_info.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/services/battery_guidance_store.dart';

sealed class BatteryFirstRunEvent extends Equatable {
  const BatteryFirstRunEvent();

  @override
  List<Object?> get props => const [];
}

final class BatteryFirstRunChecked extends BatteryFirstRunEvent {
  const BatteryFirstRunChecked();
}

final class BatteryFirstRunDone extends BatteryFirstRunEvent {
  const BatteryFirstRunDone();
}

enum BatteryFirstRunStatus { checking, required, notRequired }

final class BatteryFirstRunState extends Equatable {
  const BatteryFirstRunState(this.status);

  final BatteryFirstRunStatus status;

  @override
  List<Object?> get props => [status];
}

class BatteryFirstRunBloc
    extends Bloc<BatteryFirstRunEvent, BatteryFirstRunState> {
  BatteryFirstRunBloc({required this._platform, required this._store})
    : super(const BatteryFirstRunState(BatteryFirstRunStatus.checking)) {
    on<BatteryFirstRunEvent>(_onEvent, transformer: sequential());
  }

  final PlatformInfo _platform;
  final BatteryGuidanceStore _store;

  Future<void> _onEvent(
    BatteryFirstRunEvent event,
    Emitter<BatteryFirstRunState> emit,
  ) async {
    switch (event) {
      case BatteryFirstRunChecked():
        if (!_platform.isAndroid) {
          emit(const BatteryFirstRunState(BatteryFirstRunStatus.notRequired));
          return;
        }
        bool done;
        try {
          done = await _store.isDone();
        } catch (e) {
          AppLogger.warning('battery guidance flag read failed', e);
          done = false;
        }
        emit(
          BatteryFirstRunState(
            done
                ? BatteryFirstRunStatus.notRequired
                : BatteryFirstRunStatus.required,
          ),
        );
      case BatteryFirstRunDone():
        try {
          await _store.markDone();
        } catch (e) {
          AppLogger.warning('battery guidance flag write failed', e);
        }
        emit(const BatteryFirstRunState(BatteryFirstRunStatus.notRequired));
    }
  }
}
