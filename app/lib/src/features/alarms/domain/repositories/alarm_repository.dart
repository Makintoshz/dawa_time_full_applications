import '../../../../core/result/result.dart';
import '../entities/alarm_slot.dart';
import '../entities/parent_doses.dart';

abstract interface class AlarmRepository {
  Future<Result<void>> reschedule();

  Future<Result<AlarmSlot?>> slotForRing(String platformId);

  Future<Result<void>> confirm(AlarmSlot slot, DateTime takenAt);

  Future<Result<void>> stopRing(String platformId);

  Future<Result<void>> cancelAll();

  Future<Result<void>> clearConfirmations();

  Future<Result<ParentDoses>> doses();

  Stream<void> watchConfirmations();

  Stream<String> watchRings();

  Future<Result<String?>> activeRing();
}
