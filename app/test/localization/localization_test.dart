import 'package:app/src/localization/localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('English whatever the device language', () {
    expect(resolveAppLocale(const [Locale('ar', 'SA')]), const Locale('en'));
    expect(resolveAppLocale(const [Locale('en', 'US')]), const Locale('en'));
    expect(
      resolveAppLocale(const [Locale('fr'), Locale('en')]),
      const Locale('en'),
    );
    expect(resolveAppLocale(null), const Locale('en'));
    expect(resolveAppLocale(const []), const Locale('en'));
  });

  test('Arabic is the template and both locales are supported', () {
    expect(
      AppLocalizations.supportedLocales,
      containsAll(const [Locale('ar'), Locale('en')]),
    );
  });
}
