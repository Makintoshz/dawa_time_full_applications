import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/entities/app_language.dart';
import '../../domain/repositories/language_repository.dart';

final class PrefsLanguageRepository implements LanguageRepository {
  const PrefsLanguageRepository(this._prefs);

  static const String key = 'app_language';

  final SharedPreferences _prefs;

  @override
  AppLanguage read() {
    try {
      return AppLanguage.fromWireName(_prefs.getString(key));
    } catch (e) {
      AppLogger.warning('language choice unreadable', e);
      return AppLanguage.device;
    }
  }

  @override
  Future<Result<void>> save(AppLanguage language) async {
    try {
      final ok = await _prefs.setString(key, language.wireName);
      return ok ? const Ok(null) : const Err(CacheFailure());
    } catch (e) {
      AppLogger.warning('language choice not saved', e);
      return const Err(CacheFailure());
    }
  }
}
