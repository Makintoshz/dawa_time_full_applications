import 'package:app/src/features/alarms/data/services/alarm_texts.dart';
import 'package:app/src/features/alarms/domain/entities/dose_slot.dart';
import 'package:app/src/features/settings/domain/entities/app_language.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/alarm_data.dart';
import '../../../../helpers/settings_fakes.dart';

void main() {
  final slot = DoseSlot(
    profileId: tAlarmProfile,
    scheduledAt: DateTime.utc(2026, 12, 7, 5),
    medicines: [
      alarmMedicine('m1', name: 'دواء الضغط'),
      alarmMedicine('m2', name: 'دواء السكر'),
    ],
  );

  test('Arabic title and names joined with the list separator', () {
    final texts = LocalizedAlarmTexts(locale: const Locale('ar'));
    expect(texts.title, 'وقت الدواء');
    expect(texts.body(slot), 'دواء الضغط، دواء السكر');
  });

  test('English title', () {
    expect(
      LocalizedAlarmTexts(locale: const Locale('en')).title,
      'Medicine time',
    );
  });

  test('follows the language picked in the app, not the device (tests run on an English device)', () {
    expect(
      LocalizedAlarmTexts(languages: FakeLanguageRepository(AppLanguage.ar))
          .title,
      'وقت الدواء',
    );
  });

  test('no pick: the device language', () {
    expect(
      LocalizedAlarmTexts(languages: FakeLanguageRepository()).title,
      'Medicine time',
    );
  });
}
