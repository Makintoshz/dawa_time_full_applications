import '../../../../core/result/result.dart';
import '../entities/app_language.dart';

abstract interface class LanguageRepository {
  AppLanguage read();

  Future<Result<void>> save(AppLanguage language);
}
