import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/alarm_slot.dart';
import '../repositories/alarm_repository.dart';

class GetRingSlot implements UseCase<AlarmSlot?, String> {
  const GetRingSlot(this._repository);

  final AlarmRepository _repository;

  @override
  Future<Result<AlarmSlot?>> call(String platformId) =>
      _repository.slotForRing(platformId);
}
