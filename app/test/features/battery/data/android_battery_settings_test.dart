import 'package:app/src/core/alarm/alarm_permission_service_impl.dart';
import 'package:app/src/features/battery/data/services/android_battery_settings.dart';
import 'package:app/src/features/battery/domain/entities/phone_maker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../helpers/mocks.dart';

class _FakeApi implements PermissionApi {
  PermissionStatus answer = PermissionStatus.denied;
  bool throwOnStatus = false;
  bool throwOnRequest = false;
  final List<Permission> checked = [];
  final List<Permission> requested = [];

  @override
  Future<PermissionStatus> status(Permission permission) async {
    checked.add(permission);
    if (throwOnStatus) throw StateError('no plugin');
    return answer;
  }

  @override
  Future<PermissionStatus> request(Permission permission) async {
    requested.add(permission);
    if (throwOnRequest) throw StateError('no plugin');
    return PermissionStatus.granted;
  }

  @override
  Future<bool> openSettings() async => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(AndroidBatterySettings.deviceChannelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _FakeApi api;
  late MockAppSettingsOpener opener;
  late Object? manufacturer;

  setUp(() {
    api = _FakeApi();
    opener = MockAppSettingsOpener();
    when(() => opener.open()).thenAnswer((_) async {});
    manufacturer = 'Xiaomi';
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'manufacturer') throw MissingPluginException();
      if (manufacturer is Exception) throw manufacturer!;
      return manufacturer;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  AndroidBatterySettings build() =>
      AndroidBatterySettings(settings: opener, api: api);

  test('exempt only when ignoreBatteryOptimizations is granted', () async {
    expect(await build().isExempt(), isFalse);
    api.answer = PermissionStatus.granted;
    expect(await build().isExempt(), isTrue);
    expect(api.checked.toSet(), {Permission.ignoreBatteryOptimizations});
  });

  test('a throwing status answers not exempt', () async {
    api.throwOnStatus = true;
    expect(await build().isExempt(), isFalse);
  });

  test(
    'the request asks for ignoreBatteryOptimizations; errors are swallowed',
    () async {
      await build().requestExemption();
      expect(api.requested, [Permission.ignoreBatteryOptimizations]);
      api.throwOnRequest = true;
      await build().requestExemption();
    },
  );

  test('app settings go through the opener', () async {
    await build().openAppSettings();
    verify(() => opener.open()).called(1);
    when(() => opener.open()).thenThrow(StateError('boom'));
    await build().openAppSettings();
  });

  test('maker from the device channel; other maker, null or a channel error → null', () async {
    expect(await build().maker(), PhoneMaker.xiaomi);
    manufacturer = 'samsung';
    expect(await build().maker(), PhoneMaker.samsung);
    manufacturer = 'Google';
    expect(await build().maker(), isNull);
    manufacturer = null;
    expect(await build().maker(), isNull);
    manufacturer = PlatformException(code: 'x');
    expect(await build().maker(), isNull);
  });
}
