import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/usecases/usecase.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/onboarding/domain/repositories/push_token_provider.dart';
import 'package:app/src/features/onboarding/domain/usecases/get_device_session.dart';
import 'package:app/src/features/onboarding/domain/usecases/register_device.dart';
import 'package:app/src/features/onboarding/domain/usecases/reset_on_fresh_install.dart';
import 'package:app/src/features/onboarding/domain/usecases/start_push_token_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/mocks.dart';

class _FakePushTokens implements PushTokenProvider {
  _FakePushTokens(this.tokens);

  final List<String> tokens;

  @override
  Future<void> start(PushTokenCallback onToken) async {
    for (final token in tokens) {
      await onToken(token);
    }
  }

  @override
  Future<void> stop() async {}
}

class _SkippedPushTokens implements PushTokenProvider {
  @override
  Future<void> start(PushTokenCallback onToken) async {}

  @override
  Future<void> stop() async {}
}

void main() {
  late MockDeviceRepository repository;

  setUp(() => repository = MockDeviceRepository());

  test('GetDeviceSession reads the stored session', () async {
    when(() => repository.getSession())
        .thenAnswer((_) async => const Ok(tFollowerSession));
    expect(
      (await GetDeviceSession(repository)(const NoParams())).dataOrNull,
      tFollowerSession,
    );
  });

  test('RegisterDevice registers the chosen role', () async {
    when(() => repository.register(DeviceRole.parent))
        .thenAnswer((_) async => const Ok(tParentSession));
    expect(
      (await RegisterDevice(repository)(DeviceRole.parent)).dataOrNull,
      tParentSession,
    );
  });

  test('ResetOnFreshInstall delegates to the repository', () async {
    when(() => repository.resetIfFreshInstall())
        .thenAnswer((_) async => const Ok(true));
    expect(
      (await ResetOnFreshInstall(repository)(const NoParams())).dataOrNull,
      isTrue,
    );
  });

  group('StartPushTokenSync', () {
    test('uploads the issued token and each rotation', () async {
      when(() => repository.uploadPushToken(any()))
          .thenAnswer((_) async => const Ok(null));

      await StartPushTokenSync(repository, _FakePushTokens(['t1', 't2']))(
        const NoParams(),
      );

      verify(() => repository.uploadPushToken('t1')).called(1);
      verify(() => repository.uploadPushToken('t2')).called(1);
    });

    test('an upload failure does not throw', () async {
      when(() => repository.uploadPushToken(any()))
          .thenAnswer((_) async => const Err(NetworkFailure()));

      final result = await StartPushTokenSync(
        repository,
        _FakePushTokens(['t1']),
      )(const NoParams());

      expect(result.isSuccess, isTrue);
    });

    test('Firebase missing: nothing is uploaded', () async {
      final result = await StartPushTokenSync(repository, _SkippedPushTokens())(
        const NoParams(),
      );

      expect(result.isSuccess, isTrue);
      verifyNever(() => repository.uploadPushToken(any()));
    });
  });
}
