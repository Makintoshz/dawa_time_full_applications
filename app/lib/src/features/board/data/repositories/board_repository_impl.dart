import '../../../../core/error/failures.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/today_board.dart';
import '../../domain/repositories/board_repository.dart';
import '../datasources/board_remote_datasource.dart';

final class BoardRepositoryImpl implements BoardRepository {
  const BoardRepositoryImpl(this._remote);

  final BoardRemoteDataSource _remote;

  @override
  Future<Result<TodayBoard>> getTodayBoard(String profileId) async {
    try {
      return Ok(await _remote.fetchTodayBoard(profileId));
    } catch (e) {
      return Err(exceptionToFailure(e));
    }
  }
}
