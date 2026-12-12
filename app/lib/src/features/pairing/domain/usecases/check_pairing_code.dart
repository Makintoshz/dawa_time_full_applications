import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/pairing_code_status.dart';
import '../repositories/pairing_repository.dart';

class CheckPairingCode implements UseCase<PairingCodeStatus, String> {
  const CheckPairingCode(this._repository);

  final PairingRepository _repository;

  @override
  Future<Result<PairingCodeStatus>> call(String id) =>
      _repository.checkCode(id);
}
