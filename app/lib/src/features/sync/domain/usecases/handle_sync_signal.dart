import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/parent_snapshot.dart';
import '../entities/sync_signal.dart';
import '../repositories/sync_repository.dart';

class HandleSyncSignal implements UseCase<ParentSnapshot?, SyncSignal> {
  const HandleSyncSignal(this._repository);

  final SyncRepository _repository;

  @override
  Future<Result<ParentSnapshot?>> call(SyncSignal signal) async {
    final local = await _repository.readLocal();
    final stored = local.dataOrNull?.version ?? 0;
    if (signal.version <= stored) return local;
    return _repository.sync();
  }
}
