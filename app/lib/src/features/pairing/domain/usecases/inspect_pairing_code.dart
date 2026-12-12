import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/pairing_repository.dart';

class InspectPairingCode implements UseCase<bool, String> {
  const InspectPairingCode(this._repository);

  final PairingRepository _repository;

  @override
  Future<Result<bool>> call(String code) => _repository.inspectCode(code);
}
