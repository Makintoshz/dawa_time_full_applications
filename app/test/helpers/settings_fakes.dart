import 'package:app/src/core/result/result.dart';
import 'package:app/src/features/settings/domain/entities/app_language.dart';
import 'package:app/src/features/settings/domain/repositories/language_repository.dart';
import 'package:app/src/features/settings/domain/services/app_version_source.dart';
import 'package:app/src/features/settings/presentation/bloc/language_cubit.dart';

final class FakeLanguageRepository implements LanguageRepository {
  FakeLanguageRepository([this.stored = AppLanguage.device]);

  AppLanguage stored;
  final List<AppLanguage> saved = [];

  @override
  AppLanguage read() => stored;

  @override
  Future<Result<void>> save(AppLanguage language) async {
    saved.add(language);
    stored = language;
    return const Ok(null);
  }
}

final class FakeAppVersionSource implements AppVersionSource {
  const FakeAppVersionSource([this.value = '1.0.0']);

  final String value;

  @override
  Future<String> version() async => value;
}

LanguageCubit languageCubitWith([AppLanguage stored = AppLanguage.device]) =>
    LanguageCubit(FakeLanguageRepository(stored));
