import 'package:app/src/features/escalation/data/services/missed_dose_texts.dart';
import 'package:app/src/features/settings/domain/entities/app_language.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/settings_fakes.dart';

void main() {
  test('follows the language picked in the app, not the device (tests run on an English device)', () {
    final texts = LocalizedMissedDoseTexts(
      languages: FakeLanguageRepository(AppLanguage.ar),
    );
    expect(texts.body, 'فيه جرعة ما تأكدت. افتح التطبيق للتفاصيل.');
    expect(texts.channelName, 'جرعات ما تأكدت');
  });

  test('no pick: the device language', () {
    expect(
      LocalizedMissedDoseTexts(languages: FakeLanguageRepository()).body,
      'A dose was not confirmed. Open the app for details.',
    );
  });
}
