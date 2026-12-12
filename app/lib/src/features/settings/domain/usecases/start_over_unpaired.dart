import '../../../../core/lifecycle/deletion_guard.dart';
import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../../../onboarding/domain/entities/device_role.dart';
import '../../../onboarding/domain/repositories/device_repository.dart';
import '../repositories/language_repository.dart';
import 'wipe_local_device.dart';

class StartOverUnpaired implements UseCase<void, NoParams> {
  const StartOverUnpaired({
    required this._devices,
    required this._wipe,
    required this._guard,
    required this._languages,
  });

  final DeviceRepository _devices;
  final WipeLocalDevice _wipe;
  final DeletionGuard _guard;
  final LanguageRepository _languages;

  @override
  Future<Result<void>> call(NoParams params) async {
    final language = _languages.read();
    _guard.begin();
    try {
      final remote = await _devices.deleteRemote();
      if (remote case Err(:final failure)) {
        AppLogger.warning('start over: remote delete failed', failure);
      }
      return await _wipe(DeviceRole.parent);
    } finally {
      _guard.end();
      final saved = await _languages.save(language);
      if (saved case Err(:final failure)) {
        AppLogger.warning('start over: language choice not restored', failure);
      }
    }
  }
}
