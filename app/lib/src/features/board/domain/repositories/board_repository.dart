import '../../../../core/result/result.dart';
import '../entities/today_board.dart';

abstract interface class BoardRepository {
  Future<Result<TodayBoard>> getTodayBoard(String profileId);
}
