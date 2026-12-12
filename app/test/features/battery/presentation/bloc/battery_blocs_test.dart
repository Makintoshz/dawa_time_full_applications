import 'package:app/src/core/alarm/platform_info.dart';
import 'package:app/src/features/battery/domain/entities/phone_maker.dart';
import 'package:app/src/features/battery/presentation/bloc/battery_first_run_bloc.dart';
import 'package:app/src/features/battery/presentation/bloc/battery_guidance_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/battery_fakes.dart';

void main() {
  const android = PlatformInfo(platform: AppPlatform.android);
  const ios = PlatformInfo(platform: AppPlatform.ios, iosMajor: 26);

  group('BatteryFirstRunBloc', () {
    late FakeBatteryGuidanceStore store;
    setUp(() => store = FakeBatteryGuidanceStore());

    BatteryFirstRunState status(BatteryFirstRunStatus s) =>
        BatteryFirstRunState(s);

    blocTest<BatteryFirstRunBloc, BatteryFirstRunState>(
      'Android, flag unset → required; done → stored, not required',
      build: () => BatteryFirstRunBloc(platform: android, store: store),
      act: (bloc) => bloc
        ..add(const BatteryFirstRunChecked())
        ..add(const BatteryFirstRunDone()),
      expect: () => [
        status(BatteryFirstRunStatus.required),
        status(BatteryFirstRunStatus.notRequired),
      ],
      verify: (_) => expect(store.done, isTrue),
    );

    blocTest<BatteryFirstRunBloc, BatteryFirstRunState>(
      'Android, flag stored → not required',
      build: () => BatteryFirstRunBloc(
        platform: android,
        store: FakeBatteryGuidanceStore(done: true),
      ),
      act: (bloc) => bloc.add(const BatteryFirstRunChecked()),
      expect: () => [status(BatteryFirstRunStatus.notRequired)],
    );

    blocTest<BatteryFirstRunBloc, BatteryFirstRunState>(
      'iOS → never required, the flag is not read',
      build: () => BatteryFirstRunBloc(
        platform: ios,
        store: store..readError = StateError('unused'),
      ),
      act: (bloc) => bloc.add(const BatteryFirstRunChecked()),
      expect: () => [status(BatteryFirstRunStatus.notRequired)],
    );

    blocTest<BatteryFirstRunBloc, BatteryFirstRunState>(
      'a failed read shows the guidance; a failed write still goes home',
      build: () => BatteryFirstRunBloc(
        platform: android,
        store: store
          ..readError = StateError('read')
          ..writeError = StateError('write'),
      ),
      act: (bloc) => bloc
        ..add(const BatteryFirstRunChecked())
        ..add(const BatteryFirstRunDone()),
      expect: () => [
        status(BatteryFirstRunStatus.required),
        status(BatteryFirstRunStatus.notRequired),
      ],
      verify: (_) => expect(store.writes, 1),
    );
  });

  group('BatteryGuidanceBloc', () {
    blocTest<BatteryGuidanceBloc, BatteryGuidanceState>(
      'opened reads the maker and the exemption',
      build: () => BatteryGuidanceBloc(
        settings: FakeBatterySettings(phoneMaker: PhoneMaker.samsung),
      ),
      act: (bloc) => bloc.add(const BatteryGuidanceOpened()),
      expect: () => [
        const BatteryGuidanceState(
          loading: false,
          exempt: false,
          maker: PhoneMaker.samsung,
        ),
      ],
    );

    final settings = FakeBatterySettings(
      phoneMaker: PhoneMaker.xiaomi,
      grantOnRequest: true,
    );
    blocTest<BatteryGuidanceBloc, BatteryGuidanceState>(
      'a granted request is rechecked at once; app settings open once',
      build: () => BatteryGuidanceBloc(settings: settings),
      act: (bloc) => bloc
        ..add(const BatteryGuidanceOpened())
        ..add(const BatteryExemptionRequested())
        ..add(const BatteryAppSettingsRequested()),
      expect: () => [
        const BatteryGuidanceState(
          loading: false,
          exempt: false,
          maker: PhoneMaker.xiaomi,
        ),
        const BatteryGuidanceState(
          loading: false,
          exempt: true,
          maker: PhoneMaker.xiaomi,
        ),
      ],
      verify: (_) {
        expect(settings.exemptionRequests, 1);
        expect(settings.appSettingsOpens, 1);
      },
    );

    final later = FakeBatterySettings();
    blocTest<BatteryGuidanceBloc, BatteryGuidanceState>(
      'granted in the system settings: the recheck (resume) marks it done',
      build: () => BatteryGuidanceBloc(settings: later),
      act: (bloc) async {
        bloc.add(const BatteryGuidanceOpened());
        await Future<void>.delayed(Duration.zero);
        later.exempt = true;
        bloc.add(const BatteryGuidanceRechecked());
      },
      expect: () => [
        const BatteryGuidanceState(loading: false, exempt: false),
        const BatteryGuidanceState(loading: false, exempt: true),
      ],
    );
  });
}
