import '../repositories/alarm_repository.dart';

class WatchRings {
  const WatchRings(this._repository);

  final AlarmRepository _repository;

  Stream<String> call() => _repository.watchRings();
}
