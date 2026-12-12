import '../../../../core/error/failures.dart';
import '../../../../core/lifecycle/deletion_guard.dart';
import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/utils/logger.dart';
import '../../../alarms/domain/usecases/cancel_all_alarms.dart';
import '../../../alarms/domain/usecases/clear_local_confirmations.dart';
import '../../../onboarding/domain/entities/device_role.dart';
import '../../../onboarding/domain/usecases/register_device.dart';
import '../../../sync/domain/usecases/clear_local_parent_copy.dart';
import '../repositories/pairing_repository.dart';

class RecoverReplacedParentDevice implements UseCase<void, NoParams> {
  const RecoverReplacedParentDevice({
    required this._registerDevice,
    required this._repository,
    required this._clearLocal,
    required this._cancelAlarms,
    required this._clearConfirmations,
    required this._deleting,
  });

  final RegisterDevice _registerDevice;
  final PairingRepository _repository;
  final ClearLocalParentCopy _clearLocal;
  final CancelAllAlarms _cancelAlarms;
  final ClearLocalConfirmations _clearConfirmations;
  final DeletionGuard _deleting;

  @override
  Future<Result<void>> call(NoParams params) async {
    if (_deleting.isActive) return const Err(CancelledFailure());
    final registered = await _registerDevice(DeviceRole.parent);
    if (registered case Err(:final failure)) return Err(failure);
    await _repository.clearPairedProfileId();
    final cancelled = await _cancelAlarms(const NoParams());
    if (cancelled case Err(:final failure)) {
      AppLogger.warning('replaced phone alarm cancel failed', failure);
    }
    final cleared = await _clearLocal(const NoParams());
    if (cleared case Err(:final failure)) {
      AppLogger.warning('replaced phone wipe failed', failure);
    }
    final forgotten = await _clearConfirmations(const NoParams());
    if (forgotten case Err(:final failure)) {
      AppLogger.warning('replaced phone confirmation wipe failed', failure);
    }
    final again = await _cancelAlarms(const NoParams());
    if (again case Err(:final failure)) {
      AppLogger.warning('replaced phone alarm re-cancel failed', failure);
    }
    return const Ok(null);
  }
}
