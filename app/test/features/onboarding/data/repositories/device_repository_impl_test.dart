import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/onboarding/data/repositories/device_repository_impl.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

void main() {
  late MockDeviceRemoteDataSource remote;
  late MockDeviceLocalDataSource local;
  late MockDeviceInfoDataSource info;
  late DeviceRepositoryImpl repository;

  setUpAll(registerFallbacks);

  setUp(() {
    remote = MockDeviceRemoteDataSource();
    local = MockDeviceLocalDataSource();
    info = MockDeviceInfoDataSource();
    repository = DeviceRepositoryImpl(remote: remote, local: local, info: info);
    when(() => info.read()).thenAnswer((_) async => tDeviceInfo);
  });

  group('register', () {
    test('stores token and session, returns the session', () async {
      when(() => remote.register(DeviceRole.follower, tDeviceInfo))
          .thenAnswer((_) async => tRegistration);
      when(
        () => local.saveSession(
          token: any(named: 'token'),
          session: any(named: 'session'),
        ),
      ).thenAnswer((_) async {});

      final result = await repository.register(DeviceRole.follower);

      expect(result.dataOrNull, tFollowerSession);
      verify(
        () => local.saveSession(token: '1|secret', session: tFollowerSession),
      ).called(1);
    });

    test('network error → NetworkFailure, nothing stored', () async {
      when(() => remote.register(any(), any()))
          .thenThrow(const NetworkException());

      final result = await repository.register(DeviceRole.follower);

      expect(result.failureOrNull, const NetworkFailure());
      verifyNever(
        () => local.saveSession(
          token: any(named: 'token'),
          session: any(named: 'session'),
        ),
      );
    });

    test('429 → RateLimitFailure', () async {
      when(() => remote.register(any(), any()))
          .thenThrow(const RateLimitException());

      expect(
        (await repository.register(DeviceRole.parent)).failureOrNull,
        isA<RateLimitFailure>(),
      );
    });

    test('storage failure → CacheFailure', () async {
      when(() => remote.register(any(), any()))
          .thenAnswer((_) async => tRegistration);
      when(
        () => local.saveSession(
          token: any(named: 'token'),
          session: any(named: 'session'),
        ),
      ).thenThrow(const CacheException());

      expect(
        (await repository.register(DeviceRole.follower)).failureOrNull,
        const CacheFailure(),
      );
    });

    test(
      'retry after a failed save re-saves without registering again',
      () async {
        when(() => remote.register(any(), any()))
            .thenAnswer((_) async => tRegistration);
        var saveCalls = 0;
        when(
          () => local.saveSession(
            token: any(named: 'token'),
            session: any(named: 'session'),
          ),
        ).thenAnswer((_) async {
          if (saveCalls++ == 0) throw const CacheException();
        });

        expect(
          (await repository.register(DeviceRole.follower)).failureOrNull,
          const CacheFailure(),
        );
        final retry = await repository.register(DeviceRole.follower);

        expect(retry.dataOrNull, tFollowerSession);
        verify(() => remote.register(any(), any())).called(1);
        verify(
          () => local.saveSession(token: '1|secret', session: tFollowerSession),
        ).called(2);
      },
    );
  });

  group('resetIfFreshInstall', () {
    test(
      'fresh install: deletes the stored session, then writes the marker',
      () async {
        when(() => local.isInstallMarked()).thenAnswer((_) async => false);
        when(() => local.clearSession()).thenAnswer((_) async {});
        when(() => local.markInstalled()).thenAnswer((_) async {});

        final result = await repository.resetIfFreshInstall();

        expect(result.dataOrNull, isTrue);
        verifyInOrder([
          () => local.clearSession(),
          () => local.markInstalled(),
        ]);
      },
    );

    test('marker present: keeps the session', () async {
      when(() => local.isInstallMarked()).thenAnswer((_) async => true);

      expect((await repository.resetIfFreshInstall()).dataOrNull, isFalse);
      verifyNever(() => local.clearSession());
    });

    test('clear fails: the marker is not written', () async {
      when(() => local.isInstallMarked()).thenAnswer((_) async => false);
      when(() => local.clearSession()).thenThrow(const CacheException());

      expect((await repository.resetIfFreshInstall()).isFailure, isTrue);
      verifyNever(() => local.markInstalled());
    });
  });

  test('getSession returns the stored session', () async {
    when(() => local.readSession()).thenAnswer((_) async => tParentSession);

    expect((await repository.getSession()).dataOrNull, tParentSession);
  });

  test('uploadPushToken forwards and maps failures', () async {
    when(() => remote.updatePushToken('fcm')).thenAnswer((_) async {});
    expect(await repository.uploadPushToken('fcm'), isA<Ok<void>>());

    when(() => remote.updatePushToken('fcm'))
        .thenThrow(const UnauthorizedException());
    expect(
      (await repository.uploadPushToken('fcm')).failureOrNull,
      const AuthFailure(),
    );
  });
}
