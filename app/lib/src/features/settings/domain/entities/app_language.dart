enum AppLanguage {
  device('device'),
  ar('ar'),
  en('en');

  const AppLanguage(this.wireName);

  final String wireName;

  String? get languageCode => switch (this) {
    AppLanguage.device => null,
    AppLanguage.ar => 'ar',
    AppLanguage.en => 'en',
  };

  static AppLanguage fromWireName(String? value) =>
      AppLanguage.values.firstWhere(
        (language) => language.wireName == value,
        orElse: () => AppLanguage.device,
      );
}
