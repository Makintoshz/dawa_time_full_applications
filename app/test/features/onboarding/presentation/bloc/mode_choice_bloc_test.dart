import 'dart:async';

import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/onboarding/domain/entities/device_session.dart';
import 'package:app/src/features/onboarding/presentation/bloc/mode_choice_bloc.dart';
import 'package:app/src/features/onboarding/presentation/bloc/mode_choice_event.dart';
import 'package:app/src/features/onboarding/presentation/bloc/mode_choice_state.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockRegisterDevice registerDevice;

  setUpAll(registerFallbacks);
  setUp(() => registerDevice = MockRegisterDevice());

  blocTest<ModeChoiceBloc, ModeChoiceState>(
    'follower chosen → submitting → succeeded',
    build: () {
      when(() => registerDevice(DeviceRole.follower))
          .thenAnswer((_) async => const Ok(tFollowerSession));
      return ModeChoiceBloc(registerDevice: registerDevice);
    },
    act: (bloc) => bloc.add(const ModeChosen(DeviceRole.follower)),
    expect: () => const [
      ModeChoiceSubmitting(DeviceRole.follower),
      ModeChoiceSucceeded(tFollowerSession),
    ],
  );

  blocTest<ModeChoiceBloc, ModeChoiceState>(
    'failure keeps the role for retry',
    build: () {
      when(() => registerDevice(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));
      return ModeChoiceBloc(registerDevice: registerDevice);
    },
    act: (bloc) => bloc.add(const ModeChosen(DeviceRole.parent)),
    expect: () => const [
      ModeChoiceSubmitting(DeviceRole.parent),
      ModeChoiceFailed(role: DeviceRole.parent, failure: NetworkFailure()),
    ],
  );

  blocTest<ModeChoiceBloc, ModeChoiceState>(
    'retry re-sends the chosen role',
    build: () {
      when(() => registerDevice(DeviceRole.parent))
          .thenAnswer((_) async => const Ok(tParentSession));
      return ModeChoiceBloc(registerDevice: registerDevice);
    },
    seed: () => const ModeChoiceFailed(
      role: DeviceRole.parent,
      failure: RateLimitFailure(),
    ),
    act: (bloc) => bloc.add(const ModeChoiceRetried()),
    expect: () => const [
      ModeChoiceSubmitting(DeviceRole.parent),
      ModeChoiceSucceeded(tParentSession),
    ],
    verify: (_) => verify(() => registerDevice(DeviceRole.parent)).called(1),
  );

  blocTest<ModeChoiceBloc, ModeChoiceState>(
    'retry without a previous failure does nothing',
    build: () => ModeChoiceBloc(registerDevice: registerDevice),
    act: (bloc) => bloc.add(const ModeChoiceRetried()),
    expect: () => const <ModeChoiceState>[],
  );

  test('double taps while in flight send one request', () async {
    final completer = Completer<Result<DeviceSession>>();
    when(() => registerDevice(any())).thenAnswer((_) => completer.future);
    final bloc = ModeChoiceBloc(registerDevice: registerDevice);

    bloc
      ..add(const ModeChosen(DeviceRole.follower))
      ..add(const ModeChosen(DeviceRole.follower))
      ..add(const ModeChosen(DeviceRole.parent));
    await Future<void>.delayed(Duration.zero);
    completer.complete(const Ok(tFollowerSession));
    await Future<void>.delayed(Duration.zero);

    verify(() => registerDevice(any())).called(1);
    expect(bloc.state, const ModeChoiceSucceeded(tFollowerSession));
    await bloc.close();
  });
}
