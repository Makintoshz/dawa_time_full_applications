import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/pairing_repository.dart';

class GetParentPairingState implements UseCase<String?, NoParams> {
  const GetParentPairingState(this._repository);

  final PairingRepository _repository;

  @override
  Future<Result<String?>> call(NoParams params) async {
    final cached = await _repository.readPairedProfileId();
    final cachedId = cached.dataOrNull;
    if (cachedId != null) return Ok(cachedId);
    return _repository.fetchAttachedProfileId();
  }
}
