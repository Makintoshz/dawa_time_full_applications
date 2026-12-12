import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String arb(String language) {
    final json = jsonDecode(
      File('lib/src/localization/app_$language.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    return json['doseMissedNotificationBody'] as String;
  }

  String iosString(String language) {
    final text = File('ios/Runner/$language.lproj/Localizable.strings')
        .readAsStringSync();
    final match = RegExp(
      r'^"DOSE_MISSED_BODY"\s*=\s*"(.*)";\s*$',
      multiLine: true,
    ).firstMatch(text);
    expect(match, isNotNull, reason: '$language DOSE_MISSED_BODY');
    return match!.group(1)!;
  }

  for (final language in ['ar', 'en']) {
    test(
      '$language DOSE_MISSED_BODY equals the ARB doseMissedNotificationBody',
      () {
        expect(iosString(language), arb(language));
      },
    );
  }

  test('the Xcode project ships both strings files', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    expect(project, contains('path = ar.lproj/Localizable.strings;'));
    expect(project, contains('path = en.lproj/Localizable.strings;'));
    expect(project, contains('Localizable.strings in Resources'));
    expect(RegExp(r'knownRegions = \([^)]*\bar,').hasMatch(project), isTrue);
  });

  test('a device in neither language falls back to Arabic, like the app', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    expect(project, contains('developmentRegion = ar;'));
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(
      RegExp(r'<key>CFBundleDevelopmentRegion</key>\s*<string>ar</string>')
          .hasMatch(plist),
      isTrue,
    );
  });
}
