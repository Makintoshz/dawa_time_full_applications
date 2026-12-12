import 'dart:ui' show Locale, PlatformDispatcher;

import '../../../../localization/localization.dart';
import '../../domain/entities/dose_slot.dart';
import '../../../settings/domain/repositories/language_repository.dart';

abstract interface class AlarmTexts {
  String get title;

  String body(DoseSlot slot);
}

final class LocalizedAlarmTexts implements AlarmTexts {
  LocalizedAlarmTexts({this._locale, this._languages});

  final Locale? _locale;
  final LanguageRepository? _languages;

  AppLocalizations get _l10n {
    final picked = _languages?.read().languageCode;
    return lookupAppLocalizations(
      _locale ??
          (picked != null
              ? Locale(picked)
              : resolveAppLocale([PlatformDispatcher.instance.locale])),
    );
  }

  @override
  String get title => _l10n.alarmNotificationTitle;

  @override
  String body(DoseSlot slot) =>
      slot.medicines.map((m) => m.name).join(_l10n.listSeparator);
}
