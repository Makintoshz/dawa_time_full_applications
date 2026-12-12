import 'dart:async';

import 'package:app/src/core/alarm/platform_info.dart';
import 'package:app/src/core/di/injection.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/alarms/domain/entities/parent_doses.dart';
import 'package:app/src/features/alarms/domain/usecases/get_parent_doses.dart';
import 'package:app/src/features/alarms/domain/usecases/watch_confirmations.dart';
import 'package:app/src/features/battery/presentation/bloc/battery_first_run_bloc.dart';
import 'package:app/src/features/battery/presentation/bloc/battery_guidance_bloc.dart';
import 'package:app/src/features/parent_home/presentation/bloc/parent_doses_bloc.dart';
import 'package:mocktail/mocktail.dart';

import 'battery_fakes.dart';

class MockGetParentDoses extends Mock implements GetParentDoses {}

class MockWatchConfirmations extends Mock implements WatchConfirmations {}

final class ParentHomeFakes {
  ParentHomeFakes._(
    this.getDoses,
    this.confirmations,
    this.store,
    this.settings,
  );

  final MockGetParentDoses getDoses;
  final StreamController<void> confirmations;
  final FakeBatteryGuidanceStore store;
  final FakeBatterySettings settings;

  void answer(ParentDoses doses) =>
      when(() => getDoses(any())).thenAnswer((_) async => Ok(doses));
}

ParentHomeFakes registerParentHomeFakes({
  PlatformInfo platform = const PlatformInfo(platform: AppPlatform.other),
  bool guidanceDone = false,
  DateTime Function()? clock,
}) {
  final getDoses = MockGetParentDoses();
  when(() => getDoses(any()))
      .thenAnswer((_) async => const Ok(ParentDoses.empty));
  final confirmations = StreamController<void>.broadcast();
  final watch = MockWatchConfirmations();
  when(() => watch()).thenAnswer((_) => confirmations.stream);
  final store = FakeBatteryGuidanceStore(done: guidanceDone);
  final settings = FakeBatterySettings();
  sl.registerSingleton<PlatformInfo>(platform);
  sl.registerFactory<ParentDosesBloc>(
    () => ParentDosesBloc(
      getDoses: getDoses,
      watchConfirmations: watch,
      clock: clock,
    ),
  );
  sl.registerFactory<BatteryFirstRunBloc>(
    () => BatteryFirstRunBloc(platform: platform, store: store),
  );
  sl.registerFactory<BatteryGuidanceBloc>(
    () => BatteryGuidanceBloc(settings: settings),
  );
  return ParentHomeFakes._(getDoses, confirmations, store, settings);
}
