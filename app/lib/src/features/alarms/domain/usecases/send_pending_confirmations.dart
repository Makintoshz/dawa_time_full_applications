import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/confirmation_outbox_repository.dart';

class SendPendingConfirmations implements UseCase<void, NoParams> {
  const SendPendingConfirmations(this._repository);

  final ConfirmationOutboxRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) => _repository.send();
}
