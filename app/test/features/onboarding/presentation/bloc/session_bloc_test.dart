import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/onboarding/domain/usecases/get_device_session.dart';
import 'package:app/src/features/onboarding/domain/usecases/reset_on_fresh_install.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_bloc.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_event.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_state.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockStartPushTokenSync startPush;
  late MockDeviceRepository repository;

  setUpAll(() => registerFallbackValue(const NoParams()));

  setUp(() {
    startPush = MockStartPushTokenSync();
    repository = MockDeviceRepository();
    when(() => startPush(any())).thenAnswer((_) async => const Ok(null));
  });

  blocTest<SessionBloc, SessionState>(
    'registration activates the session and starts push sync',
    build: () => SessionBloc(
      initial: const SessionUnregistered(),
      startPushTokenSync: startPush,
    ),
    act: (bloc) => bloc.add(const SessionRegistered(DeviceRole.follower)),
    expect: () => const [SessionActive(DeviceRole.follower)],
    verify: (_) => verify(() => startPush(const NoParams())).called(1),
  );

  test('state exposes the role', () {
    expect(const SessionUnregistered().role, isNull);
    expect(const SessionActive(DeviceRole.parent).role, DeviceRole.parent);
  });

  group('loadInitialSessionState', () {
    Future<SessionState> load() => loadInitialSessionState(
      resetOnFreshInstall: ResetOnFreshInstall(repository),
      getDeviceSession: GetDeviceSession(repository),
    );

    test('stored follower session → active follower', () async {
      when(() => repository.resetIfFreshInstall())
          .thenAnswer((_) async => const Ok(false));
      when(() => repository.getSession())
          .thenAnswer((_) async => const Ok(tFollowerSession));

      expect(await load(), const SessionActive(DeviceRole.follower));
    });

    test(
      'fresh install wipes first, then reads nothing → unregistered',
      () async {
        when(() => repository.resetIfFreshInstall())
            .thenAnswer((_) async => const Ok(true));
        when(() => repository.getSession())
            .thenAnswer((_) async => const Ok(null));

        expect(await load(), const SessionUnregistered());
        verifyInOrder([
          () => repository.resetIfFreshInstall(),
          () => repository.getSession(),
        ]);
      },
    );

    test('storage failures start unregistered', () async {
      when(() => repository.resetIfFreshInstall())
          .thenAnswer((_) async => const Err(CacheFailure()));
      expect(await load(), const SessionUnregistered());
      verifyNever(() => repository.getSession());

      when(() => repository.resetIfFreshInstall())
          .thenAnswer((_) async => const Ok(false));
      when(() => repository.getSession())
          .thenAnswer((_) async => const Err(CacheFailure()));
      expect(await load(), const SessionUnregistered());
    });
  });
}
