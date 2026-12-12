import 'package:app/src/features/onboarding/data/datasources/device_info_datasource.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads platform, app language and IANA zone', () async {
    final info = await DeviceInfoDataSourceImpl(
      readTimezone: () async => 'Asia/Riyadh',
      readLocales: () => const [Locale('en', 'GB')],
      platform: TargetPlatform.iOS,
    ).read();

    expect(info.platform, 'ios');
    expect(info.locale, 'en');
    expect(info.timezone, 'Asia/Riyadh');
  });

  test(
    'non-English devices register as ar; a failing zone lookup sends no zone',
    () async {
      final info = await DeviceInfoDataSourceImpl(
        readTimezone: () async => throw Exception('no plugin'),
        readLocales: () => const [Locale('fr')],
        platform: TargetPlatform.android,
      ).read();

      expect(info.platform, 'android');
      expect(info.locale, 'ar');
      expect(info.timezone, isNull);
    },
  );
}
