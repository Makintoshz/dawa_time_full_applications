import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/alarm_slot.dart';
import '../repositories/alarm_repository.dart';

typedef ConfirmSlotParams = ({AlarmSlot slot, DateTime takenAt});

class ConfirmSlot implements UseCase<void, ConfirmSlotParams> {
  const ConfirmSlot(this._repository);

  final AlarmRepository _repository;

  @override
  Future<Result<void>> call(ConfirmSlotParams params) =>
      _repository.confirm(params.slot, params.takenAt);
}
