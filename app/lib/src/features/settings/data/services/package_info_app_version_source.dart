import 'package:package_info_plus/package_info_plus.dart';

import '../../domain/services/app_version_source.dart';

final class PackageInfoAppVersionSource implements AppVersionSource {
  const PackageInfoAppVersionSource();

  @override
  Future<String> version() async => (await PackageInfo.fromPlatform()).version;
}
