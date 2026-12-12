import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../services/background_sync_scheduler.dart';

class ScheduleBackgroundSync implements UseCase<void, NoParams> {
  const ScheduleBackgroundSync(this._scheduler);

  final BackgroundSyncScheduler _scheduler;

  @override
  Future<Result<void>> call(NoParams params) async {
    await _scheduler.ensureScheduled();
    return const Ok(null);
  }
}
