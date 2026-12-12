import 'package:material_ui/material_ui.dart';

TimeOfDay? parseDoseTime(String value) {
  final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(value);
  if (match == null) return null;
  return TimeOfDay(
    hour: int.parse(match.group(1)!),
    minute: int.parse(match.group(2)!),
  );
}

String doseTimeToApi(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

String localizeDigits(String value, Locale locale) {
  if (locale.languageCode != 'ar') return value;
  return value.replaceAllMapped(
    RegExp('[0-9]'),
    (m) => String.fromCharCode(0x0660 + m.group(0)!.codeUnitAt(0) - 0x30),
  );
}

String formatDoseTime(BuildContext context, String value) {
  final time = parseDoseTime(value);
  final text = time == null
      ? value
      : MaterialLocalizations.of(context)
            .formatTimeOfDay(time, alwaysUse24HourFormat: true);
  return localizeDigits(text, Localizations.localeOf(context));
}

String formatDisplayDate(BuildContext context, DateTime date) => localizeDigits(
  MaterialLocalizations.of(context).formatMediumDate(date),
  Localizations.localeOf(context),
);

String formatSlotTime(BuildContext context, int hour, int minute) =>
    localizeDigits(
      '$hour:${minute.toString().padLeft(2, '0')}',
      Localizations.localeOf(context),
    );

String formatBoardTime(BuildContext context, String value) {
  final time = parseDoseTime(value);
  return time == null ? value : formatSlotTime(context, time.hour, time.minute);
}
