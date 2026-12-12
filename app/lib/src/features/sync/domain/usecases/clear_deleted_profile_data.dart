import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../../../alarms/domain/usecases/cancel_all_alarms.dart';
import '../../../alarms/domain/usecases/clear_local_confirmations.dart';
import 'clear_local_parent_copy.dart';

class ClearDeletedProfileData implements UseCase<void, NoParams> {
  const ClearDeletedProfileData({
    required this._cancelAlarms,
    required this._clearLocal,
    required this._clearConfirmations,
  });

  final CancelAllAlarms _cancelAlarms;
  final ClearLocalParentCopy _clearLocal;
  final ClearLocalConfirmations _clearConfirmations;

  @override
  Future<Result<void>> call(NoParams params) async {
    await _step(
      'deleted profile alarm cancel failed',
      () => _cancelAlarms(const NoParams()),
    );
    await _step(
      'deleted profile local copy wipe failed',
      () => _clearLocal(const NoParams()),
    );
    await _step(
      'deleted profile confirmation wipe failed',
      () => _clearConfirmations(const NoParams()),
    );
    await _step(
      'deleted profile alarm re-cancel failed',
      () => _cancelAlarms(const NoParams()),
    );
    return const Ok(null);
  }

  static Future<void> _step(
    String message,
    Future<Result<void>> Function() run,
  ) async {
    try {
      final result = await run();
      if (result case Err(:final failure)) AppLogger.warning(message, failure);
    } catch (e) {
      AppLogger.warning(message, e);
    }
  }
}
