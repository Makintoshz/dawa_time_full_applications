import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/sync_repository.dart';

class ClearLocalParentCopy implements UseCase<void, NoParams> {
  const ClearLocalParentCopy(this._repository);

  final SyncRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) => _repository.clearLocal();
}
