import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../pairing/domain/entities/parent_profile_summary.dart';
import '../repositories/parents_repository.dart';

class GetLinkedParents
    implements UseCase<List<ParentProfileSummary>, NoParams> {
  const GetLinkedParents(this._repository);

  final ParentsRepository _repository;

  @override
  Future<Result<List<ParentProfileSummary>>> call(NoParams params) =>
      _repository.getLinkedParents();
}
