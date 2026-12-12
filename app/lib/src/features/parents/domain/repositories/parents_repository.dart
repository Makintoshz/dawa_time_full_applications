import '../../../../core/result/result.dart';
import '../../../pairing/domain/entities/parent_profile_summary.dart';

abstract interface class ParentsRepository {
  Future<Result<List<ParentProfileSummary>>> getLinkedParents();

  Future<Result<void>> unlinkParent(String parentProfileId);
}
