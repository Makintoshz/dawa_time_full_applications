import '../../../../core/error/failures.dart';
import '../../../../core/lifecycle/deletion_guard.dart';
import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../onboarding/domain/entities/device_role.dart';
import '../../../onboarding/domain/repositories/device_repository.dart';
import 'wipe_local_device.dart';

class DeleteAllData implements UseCase<void, DeviceRole> {
  const DeleteAllData({
    required this._devices,
    required this._wipe,
    required this._guard,
  });

  final DeviceRepository _devices;
  final WipeLocalDevice _wipe;
  final DeletionGuard _guard;

  @override
  Future<Result<void>> call(DeviceRole role) async {
    _guard.begin();
    try {
      final result = await _devices.deleteRemote();
      switch (result) {
        case Ok() || Err(failure: AuthFailure()):
          return await _wipe(role);
        case Err(:final failure):
          return Err(failure);
      }
    } finally {
      _guard.end();
    }
  }
}
