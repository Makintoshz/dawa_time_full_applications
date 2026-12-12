import 'package:app/src/features/onboarding/data/datasources/device_local_datasource.dart';
import 'package:app/src/features/onboarding/domain/entities/device_role.dart';
import 'package:app/src/features/onboarding/domain/entities/device_session.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<DeviceLocalDataSourceImpl> build({
    Map<String, String> secure = const {},
    Map<String, Object> prefs = const {},
  }) async {
    FlutterSecureStorage.setMockInitialValues(Map.of(secure));
    SharedPreferences.setMockInitialValues(Map.of(prefs));
    return DeviceLocalDataSourceImpl(
      secureStorage: const FlutterSecureStorage(),
      prefs: await SharedPreferences.getInstance(),
    );
  }

  const session = DeviceSession(deviceId: '01J', role: DeviceRole.follower);

  test(
    'saves and reads a session; the token stays readable for the interceptor',
    () async {
      final local = await build();

      await local.saveSession(token: '1|abc', session: session);

      expect(await local.readSession(), session);
      expect(await local.readToken(), '1|abc');
    },
  );

  test('no session when storage is empty or partial', () async {
    expect(await (await build()).readSession(), isNull);
    expect(
      await (await build(secure: {'device_token': '1|abc', 'device_id': '01J'}))
          .readSession(),
      isNull,
    );
    expect(
      await (await build(
        secure: {
          'device_token': '1|abc',
          'device_id': '01J',
          'device_role': 'admin',
        },
      )).readSession(),
      isNull,
    );
  });

  test('clearSession deletes token, role and id', () async {
    final local = await build();
    await local.saveSession(token: '1|abc', session: session);

    await local.clearSession();

    expect(await local.readSession(), isNull);
    expect(await local.readToken(), isNull);
  });

  test('install marker is absent until marked', () async {
    final local = await build();
    expect(await local.isInstallMarked(), isFalse);

    await local.markInstalled();

    expect(await local.isInstallMarked(), isTrue);
    expect(
      (await SharedPreferences.getInstance()).getBool('install_marker'),
      isTrue,
    );
  });

  test(
    'paired profile id is saved, read, and wiped with the session',
    () async {
      final local = await build();
      expect(await local.readPairedProfileId(), isNull);

      await local.saveSession(token: '1|abc', session: session);
      await local.savePairedProfileId('01JPROFILE');
      expect(await local.readPairedProfileId(), '01JPROFILE');

      await local.clearSession();
      expect(await local.readPairedProfileId(), isNull);
    },
  );

  test('clearPairedProfileId deletes only the paired id', () async {
    final local = await build();
    await local.saveSession(token: '1|abc', session: session);
    await local.savePairedProfileId('01JPROFILE');

    await local.clearPairedProfileId();

    expect(await local.readPairedProfileId(), isNull);
    expect(await local.readSession(), session);
    expect(await local.readToken(), '1|abc');
  });
}
