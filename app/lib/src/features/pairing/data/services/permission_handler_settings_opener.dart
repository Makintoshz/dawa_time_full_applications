import 'package:permission_handler/permission_handler.dart';

import '../../domain/services/app_settings_opener.dart';

final class PermissionHandlerSettingsOpener implements AppSettingsOpener {
  const PermissionHandlerSettingsOpener();

  @override
  Future<void> open() async {
    try {
      await openAppSettings();
    } catch (_) {}
  }
}
