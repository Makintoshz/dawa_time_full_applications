import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/parent_snapshot.dart';
import '../repositories/sync_repository.dart';

class SyncParentSnapshot implements UseCase<ParentSnapshot?, NoParams> {
  const SyncParentSnapshot(this._repository);

  final SyncRepository _repository;

  @override
  Future<Result<ParentSnapshot?>> call(NoParams params) => _repository.sync();
}
