import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../../pairing/domain/entities/parent_profile_summary.dart';
import '../../domain/repositories/parents_repository.dart';
import '../datasources/parents_remote_datasource.dart';

final class ParentsRepositoryImpl implements ParentsRepository {
  const ParentsRepositoryImpl(this._remote);

  final ParentsRemoteDataSource _remote;

  @override
  Future<Result<List<ParentProfileSummary>>> getLinkedParents() async {
    try {
      final models = await _remote.fetchLinkedParents();
      return Ok(List.unmodifiable(models.map((m) => m.toEntity())));
    } catch (e) {
      return Err(exceptionToFailure(e));
    }
  }

  @override
  Future<Result<void>> unlinkParent(String parentProfileId) async {
    try {
      await _remote.unfollow(parentProfileId);
      return const Ok(null);
    } catch (e) {
      return Err(exceptionToFailure(e));
    }
  }
}
