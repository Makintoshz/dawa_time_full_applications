import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/pairing_code.dart';
import '../repositories/pairing_repository.dart';

class IssuePairingCode implements UseCase<PairingCode, NoParams> {
  const IssuePairingCode(this._repository);

  final PairingRepository _repository;

  @override
  Future<Result<PairingCode>> call(NoParams params) => _repository.issueCode();
}
