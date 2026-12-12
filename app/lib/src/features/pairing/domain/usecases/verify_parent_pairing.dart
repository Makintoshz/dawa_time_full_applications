import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/pairing_repository.dart';

class VerifyParentPairing implements UseCase<String?, NoParams> {
  const VerifyParentPairing(this._repository);

  final PairingRepository _repository;

  @override
  Future<Result<String?>> call(NoParams params) =>
      _repository.fetchAttachedProfileId();
}
