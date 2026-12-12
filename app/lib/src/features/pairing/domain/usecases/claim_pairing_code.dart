import 'package:equatable/equatable.dart';

import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/claim_intent.dart';
import '../entities/parent_profile_summary.dart';
import '../repositories/pairing_repository.dart';

final class ClaimParams extends Equatable {
  const ClaimParams({
    required this.code,
    required this.intent,
    this.displayName,
    this.parentProfileId,
  });

  final String code;
  final ClaimIntent intent;
  final String? displayName;

  final String? parentProfileId;

  @override
  List<Object?> get props => [code, intent, displayName, parentProfileId];

  @override
  String toString() => 'ClaimParams(${intent.wireName})';
}

class ClaimPairingCode implements UseCase<ParentProfileSummary, ClaimParams> {
  const ClaimPairingCode(this._repository);

  final PairingRepository _repository;

  @override
  Future<Result<ParentProfileSummary>> call(ClaimParams params) =>
      _repository.claimCode(
        code: params.code,
        intent: params.intent,
        displayName: params.displayName,
        parentProfileId: params.parentProfileId,
      );
}
