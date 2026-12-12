import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../../domain/entities/today_board.dart';
import '../models/today_board_model.dart';

abstract interface class BoardRemoteDataSource {
  Future<TodayBoard> fetchTodayBoard(String profileId);
}

final class BoardRemoteDataSourceImpl implements BoardRemoteDataSource {
  const BoardRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  static String boardPath(String profileId) =>
      '/parent-profiles/${Uri.encodeComponent(profileId)}/board';

  @override
  Future<TodayBoard> fetchTodayBoard(String profileId) =>
      guardApiCall(() async {
        final response = await _dio.get<Object?>(boardPath(profileId));
        return TodayBoardModel.fromJson(response.data);
      });
}
