import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result/result.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/entities/app_language.dart';
import '../../domain/repositories/language_repository.dart';

class LanguageCubit extends Cubit<AppLanguage> {
  LanguageCubit(this._repository) : super(_repository.read());

  final LanguageRepository _repository;

  Future<void> select(AppLanguage language) async {
    emit(language);
    final saved = await _repository.save(language);
    if (saved case Err(:final failure)) {
      AppLogger.warning('language choice not saved', failure);
    }
  }

  void resetToDevice() => emit(AppLanguage.device);
}
