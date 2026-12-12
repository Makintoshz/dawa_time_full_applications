import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/parents_repository.dart';

class UnlinkParent implements UseCase<void, String> {
  const UnlinkParent(this._repository);

  final ParentsRepository _repository;

  @override
  Future<Result<void>> call(String parentProfileId) =>
      _repository.unlinkParent(parentProfileId);
}
