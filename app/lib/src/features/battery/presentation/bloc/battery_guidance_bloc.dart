import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/phone_maker.dart';
import '../../domain/services/battery_settings.dart';

sealed class BatteryGuidanceEvent extends Equatable {
  const BatteryGuidanceEvent();

  @override
  List<Object?> get props => const [];
}

final class BatteryGuidanceOpened extends BatteryGuidanceEvent {
  const BatteryGuidanceOpened();
}

final class BatteryGuidanceRechecked extends BatteryGuidanceEvent {
  const BatteryGuidanceRechecked();
}

final class BatteryExemptionRequested extends BatteryGuidanceEvent {
  const BatteryExemptionRequested();
}

final class BatteryAppSettingsRequested extends BatteryGuidanceEvent {
  const BatteryAppSettingsRequested();
}

final class BatteryGuidanceState extends Equatable {
  const BatteryGuidanceState({
    this.loading = true,
    this.exempt = false,
    this.maker,
  });

  final bool loading;
  final bool exempt;
  final PhoneMaker? maker;

  @override
  List<Object?> get props => [loading, exempt, maker];
}

class BatteryGuidanceBloc
    extends Bloc<BatteryGuidanceEvent, BatteryGuidanceState> {
  BatteryGuidanceBloc({required this._settings})
    : super(const BatteryGuidanceState()) {
    on<BatteryGuidanceEvent>(_onEvent, transformer: sequential());
  }

  final BatterySettings _settings;

  Future<void> _onEvent(
    BatteryGuidanceEvent event,
    Emitter<BatteryGuidanceState> emit,
  ) async {
    switch (event) {
      case BatteryGuidanceOpened():
        final maker = await _settings.maker();
        final exempt = await _settings.isExempt();
        emit(
          BatteryGuidanceState(loading: false, exempt: exempt, maker: maker),
        );
      case BatteryGuidanceRechecked():
        await _recheck(emit);
      case BatteryExemptionRequested():
        await _settings.requestExemption();
        await _recheck(emit);
      case BatteryAppSettingsRequested():
        await _settings.openAppSettings();
    }
  }

  Future<void> _recheck(Emitter<BatteryGuidanceState> emit) async {
    final exempt = await _settings.isExempt();
    emit(
      BatteryGuidanceState(loading: false, exempt: exempt, maker: state.maker),
    );
  }
}
