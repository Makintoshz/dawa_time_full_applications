import '../../../../core/result/result.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/today_board.dart';
import '../repositories/board_repository.dart';

class GetTodayBoard implements UseCase<TodayBoard, String> {
  const GetTodayBoard(this._repository);

  final BoardRepository _repository;

  @override
  Future<Result<TodayBoard>> call(String profileId) =>
      _repository.getTodayBoard(profileId);
}
