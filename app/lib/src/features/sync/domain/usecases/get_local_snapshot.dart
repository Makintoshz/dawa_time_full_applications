import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/parent_snapshot.dart';
import '../repositories/sync_repository.dart';

class GetLocalSnapshot implements UseCase<ParentSnapshot?, NoParams> {
  const GetLocalSnapshot(this._repository);

  final SyncRepository _repository;

  @override
  Future<Result<ParentSnapshot?>> call(NoParams params) =>
      _repository.readLocal();
}
