import 'package:app/src/core/utils/dose_time_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  test('parses and prints HH:mm', () {
    expect(parseDoseTime('08:05'), const TimeOfDay(hour: 8, minute: 5));
    expect(parseDoseTime('24:00'), isNull);
    expect(parseDoseTime('8:00'), isNull);
    expect(doseTimeToApi(const TimeOfDay(hour: 21, minute: 0)), '21:00');
  });

  test('localizeDigits maps to Arabic-Indic only for ar', () {
    expect(localizeDigits('20:05 2026', const Locale('ar')), '٢٠:٠٥ ٢٠٢٦');
    expect(localizeDigits('20:05 2026', const Locale('en')), '20:05 2026');
  });

  testWidgets(
    'dose times and dates: Arabic-Indic digits in ar, Western in en',
    (tester) async {
      late String arTime;
      late String enTime;
      late String arDate;
      late String enDate;
      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) {
              arTime = formatDoseTime(context, '20:05');
              arDate = formatDisplayDate(context, DateTime(2026, 12, 6));
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) {
              enTime = formatDoseTime(context, '20:05');
              enDate = formatDisplayDate(context, DateTime(2026, 12, 6));
              return const SizedBox();
            },
          ),
          locale: const Locale('en'),
        ),
      );

      expect(arTime, '٢٠:٠٥');
      expect(arDate, contains('٦'));
      expect(arDate, isNot(contains(RegExp('[0-9]'))));
      expect(enTime, '20:05');
      expect(enDate, contains('6'));
      expect(enDate, isNot(contains(RegExp('[٠-٩]'))));
    },
  );
}
