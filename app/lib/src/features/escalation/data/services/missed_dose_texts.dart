import 'dart:ui' show Locale, PlatformDispatcher;

import '../../../../localization/localization.dart';
import '../../../settings/domain/repositories/language_repository.dart';

abstract interface class MissedDoseTexts {
  String get body;

  String get channelName;
}

final class LocalizedMissedDoseTexts implements MissedDoseTexts {
  LocalizedMissedDoseTexts({this._locale, this._languages});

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
  String get body => _l10n.doseMissedNotificationBody;

  @override
  String get channelName => _l10n.doseMissedChannelName;
}
