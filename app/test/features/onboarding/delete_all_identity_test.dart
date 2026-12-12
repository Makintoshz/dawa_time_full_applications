import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/onboarding/data/datasources/device_local_datasource.dart';
import 'package:app/src/features/onboarding/data/datasources/device_remote_datasource.dart';
import 'package:app/src/features/onboarding/data/repositories/device_repository_impl.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/onboarding/domain/entities/device_session.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_bloc.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_event.dart';
import 'package:app/src/features/onboarding/presentation/bloc/session_state.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_dio.dart';
import '../../helpers/mocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(registerFallbacks);

  group('local wipeIdentity', () {
    test('erases the session, the paired id and every preference, then sets the install marker again', () async {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({
        'install_marker': true,
        'app_language': 'en',
        'battery_guidance_done': true,
      });
      final prefs = await SharedPreferences.getInstance();
      final local = DeviceLocalDataSourceImpl(
        secureStorage: const FlutterSecureStorage(),
        prefs: prefs,
      );
      await local.saveSession(
        token: '1|abc',
        session: const DeviceSession(deviceId: '01J', role: DeviceRole.parent),
      );
      await local.savePairedProfileId('01JPROFILE');

      await local.wipeIdentity();

      expect(await local.readSession(), isNull);
      expect(await local.readToken(), isNull);
      expect(await local.readPairedProfileId(), isNull);
      expect(prefs.getKeys(), {'install_marker'});
      expect(await local.isInstallMarked(), isTrue);
    });
  });

  group('remote deleteMe', () {
    test('sends DELETE devices/me', () async {
      final fake = fakeDio(204);
      await DeviceRemoteDataSourceImpl(fake.dio).deleteMe();
      expect(fake.adapter.lastRequest?.method, 'DELETE');
      expect(fake.adapter.lastRequest?.uri.path, '/api/v1/devices/me');
    });

    test('401 → UnauthorizedException; 500 → ServerException', () async {
      await expectLater(
        DeviceRemoteDataSourceImpl(fakeDio(401).dio).deleteMe(),
        throwsA(isA<UnauthorizedException>()),
      );
      await expectLater(
        DeviceRemoteDataSourceImpl(
          fakeDio(500, {
            'error': {'code': 'server_error'},
          }).dio,
        ).deleteMe(),
        throwsA(isA<ServerException>()),
      );
    });
  });

  group('repository', () {
    late MockDeviceRemoteDataSource remote;
    late MockDeviceLocalDataSource local;
    late DeviceRepositoryImpl repository;

    setUp(() {
      remote = MockDeviceRemoteDataSource();
      local = MockDeviceLocalDataSource();
      repository = DeviceRepositoryImpl(
        remote: remote,
        local: local,
        info: MockDeviceInfoDataSource(),
      );
    });

    test(
      'deleteRemote maps a 401 to AuthFailure and no network to NetworkFailure',
      () async {
        when(() => remote.deleteMe()).thenAnswer((_) async {});
        expect(await repository.deleteRemote(), isA<Ok<void>>());
        when(() => remote.deleteMe()).thenThrow(const UnauthorizedException());
        expect(
          (await repository.deleteRemote()).failureOrNull,
          const AuthFailure(),
        );
        when(() => remote.deleteMe()).thenThrow(const NetworkException());
        expect(
          (await repository.deleteRemote()).failureOrNull,
          const NetworkFailure(),
        );
      },
    );

    test(
      'wipeIdentity runs the local wipe; a storage error is a CacheFailure',
      () async {
        when(() => local.wipeIdentity()).thenAnswer((_) async {});
        expect(await repository.wipeIdentity(), isA<Ok<void>>());
        when(() => local.wipeIdentity()).thenThrow(const CacheException());
        expect(
          (await repository.wipeIdentity()).failureOrNull,
          const CacheFailure(),
        );
      },
    );
  });

  blocTest<SessionBloc, SessionState>(
    'SessionCleared returns to unregistered',
    build: () => SessionBloc(
      initial: const SessionActive(DeviceRole.follower),
      startPushTokenSync: MockStartPushTokenSync(),
    ),
    act: (bloc) => bloc.add(const SessionCleared()),
    expect: () => const [SessionUnregistered()],
  );
}
