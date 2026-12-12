import '../../../../core/result/result.dart';
import '../entities/claim_intent.dart';
import '../entities/pairing_code.dart';
import '../entities/pairing_code_status.dart';
import '../entities/parent_profile_summary.dart';

abstract interface class PairingRepository {
  Future<Result<String?>> readPairedProfileId();

  Future<Result<String?>> fetchAttachedProfileId();

  Future<Result<void>> clearPairedProfileId();

  Future<Result<PairingCode>> issueCode();

  Future<Result<PairingCodeStatus>> checkCode(String id);

  Future<Result<bool>> inspectCode(String code);

  Future<Result<ParentProfileSummary>> claimCode({
    required String code,
    required ClaimIntent intent,
    String? displayName,
    String? parentProfileId,
  });
}
