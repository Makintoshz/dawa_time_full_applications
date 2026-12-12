import '../repositories/alarm_repository.dart';

class WatchConfirmations {
  const WatchConfirmations(this._repository);

  final AlarmRepository _repository;

  Stream<void> call() => _repository.watchConfirmations();
}
