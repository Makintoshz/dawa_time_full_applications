import '../../../../core/result/result.dart';

abstract interface class ConfirmationOutboxRepository {
  Future<Result<void>> send();
}
