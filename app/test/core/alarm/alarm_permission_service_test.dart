import 'package:app/src/core/alarm/alarm_permission.dart';
import 'package:app/src/core/alarm/alarm_permission_service_impl.dart';
import 'package:app/src/core/alarm/platform_info.dart';
import 'package:flutter/services.dart';
import 'package:flutter_alarmkit/flutter_alarmkit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../helpers/mocks.dart';

class _FakeApi implements PermissionApi {
  final Map<Permission, PermissionStatus> statuses = {};
  final List<Permission> requested = [];
  int opened = 0;
  bool throwOnStatus = false;

  @override
  Future<PermissionStatus> status(Permission permission) async {
    if (throwOnStatus) throw StateError('no plugin');
    return statuses[permission] ?? PermissionStatus.denied;
  }

  @override
  Future<PermissionStatus> request(Permission permission) async {
    requested.add(permission);
    return PermissionStatus.granted;
  }

  @override
  Future<bool> openSettings() async {
    opened++;
    return true;
  }
}

class _FakeIosApi implements IosPermissionApi {
  bool notifications = false;
  bool requestAnswer = false;
  AlarmAuthorizationState alarmKit = AlarmAuthorizationState.notDetermined;
  final List<String> calls = [];

  @override
  Future<bool> notificationsEnabled() async => notifications;

  @override
  Future<bool> requestNotifications() async {
    calls.add('request');
    return requestAnswer;
  }

  @override
  Future<void> openNotificationSettings() async =>
      calls.add('openNotificationSettings');

  @override
  Future<AlarmAuthorizationState> alarmKitState() async => alarmKit;

  @override
  Future<bool> requestAlarmKit() async {
    calls.add('requestAlarmKit');
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(
    AndroidAlarmPermissionService.fullScreenChannelName,
  );
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<String> channelCalls;
  late Object? canUse;

  setUp(() {
    channelCalls = [];
    canUse = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      channelCalls.add(call.method);
      if (call.method == 'canUse') {
        if (canUse is Exception) throw canUse!;
        return canUse;
      }
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  group('Android', () {
    test('notification granted, exact alarm denied, full screen allowed → exact alarm missing', () async {
      final api = _FakeApi()
        ..statuses[Permission.notification] = PermissionStatus.granted;
      expect(await AndroidAlarmPermissionService(api: api).missing(), [
        AlarmPermission.exactAlarm,
      ]);
    });

    test(
      'all three missing, in order; a throwing check counts as missing',
      () async {
        canUse = false;
        expect(await AndroidAlarmPermissionService(api: _FakeApi()).missing(), [
          AlarmPermission.notification,
          AlarmPermission.exactAlarm,
          AlarmPermission.fullScreen,
        ]);
        canUse = PlatformException(code: 'x');
        final api = _FakeApi()..throwOnStatus = true;
        expect(
          await AndroidAlarmPermissionService(api: api).missing(),
          hasLength(3),
        );
      },
    );

    test('request asks; permanently denied opens settings; full screen opens its setting', () async {
      final api = _FakeApi()
        ..statuses[Permission.scheduleExactAlarm] =
            PermissionStatus.permanentlyDenied;
      final service = AndroidAlarmPermissionService(api: api);
      await service.request(AlarmPermission.notification);
      await service.request(AlarmPermission.exactAlarm);
      await service.request(AlarmPermission.fullScreen);
      expect(api.requested, [Permission.notification]);
      expect(api.opened, 1);
      expect(channelCalls, ['openSettings']);
    });
  });

  group('iOS', () {
    test('iOS 18 checks notifications only; iOS 26 adds AlarmKit', () async {
      final api = _FakeIosApi();
      final settings = MockAppSettingsOpener();
      expect(
        await IosAlarmPermissionService(
          withAlarmKit: false,
          settings: settings,
          api: api,
        ).missing(),
        [AlarmPermission.notification],
      );
      api.notifications = true;
      expect(
        await IosAlarmPermissionService(
          withAlarmKit: true,
          settings: settings,
          api: api,
        ).missing(),
        [AlarmPermission.alarmKit],
      );
      api.alarmKit = AlarmAuthorizationState.authorized;
      expect(
        await IosAlarmPermissionService(
          withAlarmKit: true,
          settings: settings,
          api: api,
        ).missing(),
        isEmpty,
      );
    });

    test(
      'a denied notification prompt opens the notification settings',
      () async {
        final api = _FakeIosApi();
        final service = IosAlarmPermissionService(
          withAlarmKit: true,
          settings: MockAppSettingsOpener(),
          api: api,
        );
        await service.request(AlarmPermission.notification);
        expect(api.calls, ['request', 'openNotificationSettings']);
        api
          ..calls.clear()
          ..requestAnswer = true;
        await service.request(AlarmPermission.notification);
        expect(api.calls, ['request']);
      },
    );

    test('AlarmKit: not determined asks; denied opens app settings', () async {
      final api = _FakeIosApi();
      final settings = _CountingOpener();
      final service = IosAlarmPermissionService(
        withAlarmKit: true,
        settings: settings,
        api: api,
      );
      await service.request(AlarmPermission.alarmKit);
      expect(api.calls, ['requestAlarmKit']);
      api.alarmKit = AlarmAuthorizationState.denied;
      await service.request(AlarmPermission.alarmKit);
      expect(settings.opened, 1);
    });
  });

  test('other platforms need nothing', () async {
    final service = alarmPermissionServiceFor(
      const PlatformInfo(platform: AppPlatform.other),
      settings: MockAppSettingsOpener(),
    );
    expect(await service.missing(), isEmpty);
  });
}

class _CountingOpener extends MockAppSettingsOpener {
  int opened = 0;

  @override
  Future<void> open() async => opened++;
}
