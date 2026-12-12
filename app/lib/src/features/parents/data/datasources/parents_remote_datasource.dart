import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../../pairing/data/models/pairing_models.dart';

abstract interface class ParentsRemoteDataSource {
  Future<List<ParentProfileSummaryModel>> fetchLinkedParents();

  Future<void> unfollow(String parentProfileId);
}

final class ParentsRemoteDataSourceImpl implements ParentsRemoteDataSource {
  const ParentsRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  static const String parentProfilesPath = '/parent-profiles';

  @override
  Future<List<ParentProfileSummaryModel>> fetchLinkedParents() =>
      guardApiCall(() async {
        final response = await _dio.get<Object?>(parentProfilesPath);
        final data = response.data;
        if (data is Map && data['data'] is List) {
          return (data['data'] as List)
              .map(ParentProfileSummaryModel.fromJson)
              .toList(growable: false);
        }
        throw const ParsingException('unexpected parent profiles response');
      });

  @override
  Future<void> unfollow(String parentProfileId) => guardApiCall(() async {
    await _dio.delete<Object?>(
      '$parentProfilesPath/${Uri.encodeComponent(parentProfileId)}/follow',
    );
  });
}
