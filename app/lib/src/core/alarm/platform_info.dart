import 'dart:io' show Platform;

enum AppPlatform { android, ios, other }

final class PlatformInfo {
  const PlatformInfo({required this.platform, this.iosMajor});

  factory PlatformInfo.current() {
    if (Platform.isAndroid) {
      return const PlatformInfo(platform: AppPlatform.android);
    }
    if (Platform.isIOS) {
      return PlatformInfo(
        platform: AppPlatform.ios,
        iosMajor: parseIosMajor(Platform.operatingSystemVersion),
      );
    }
    return const PlatformInfo(platform: AppPlatform.other);
  }

  final AppPlatform platform;
  final int? iosMajor;

  bool get isAndroid => platform == AppPlatform.android;
  bool get isIos => platform == AppPlatform.ios;

  bool get hasAlarmKit => isIos && (iosMajor ?? 0) >= 26;

  static int? parseIosMajor(String version) {
    final match = RegExp(r'(\d+)(?:\.\d+)*').firstMatch(version);
    return match == null ? null : int.tryParse(match.group(1)!);
  }
}
