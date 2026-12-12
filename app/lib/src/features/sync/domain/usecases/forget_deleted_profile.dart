import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../../../pairing/domain/repositories/pairing_repository.dart';
import 'clear_deleted_profile_data.dart';

class ForgetDeletedProfile implements UseCase<void, NoParams> {
  const ForgetDeletedProfile({
    required this._repository,
    required this._clearData,
  });

  final PairingRepository _repository;
  final ClearDeletedProfileData _clearData;

  @override
  Future<Result<void>> call(NoParams params) async {
    try {
      final cleared = await _repository.clearPairedProfileId();
      if (cleared case Err(:final failure)) {
        AppLogger.warning('deleted profile id clear failed', failure);
      }
    } catch (e) {
      AppLogger.warning('deleted profile id clear failed', e);
    }
    return _clearData(const NoParams());
  }
}
