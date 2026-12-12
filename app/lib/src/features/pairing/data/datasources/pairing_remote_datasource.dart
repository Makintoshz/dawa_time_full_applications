import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/claim_intent.dart';
import '../models/pairing_models.dart';

abstract interface class PairingRemoteDataSource {
  Future<PairingCodeModel> issueCode();

  Future<PairingCodeStatusModel> checkCode(String id);

  Future<bool> inspectCode(String code);

  Future<ParentProfileSummaryModel> claimCode({
    required String code,
    required ClaimIntent intent,
    String? displayName,
    String? parentProfileId,
  });

  Future<String?> fetchAttachedProfileId();
}

final class PairingRemoteDataSourceImpl implements PairingRemoteDataSource {
  const PairingRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  static const String codesPath = '/pairing/codes';
  static const String inspectPath = '/pairing/inspect';
  static const String claimPath = '/pairing/claim';
  static const String mePath = '/devices/me';

  @override
  Future<PairingCodeModel> issueCode() => guardApiCall(() async {
    final response = await _dio.post<Object?>(codesPath);
    return PairingCodeModel.fromJson(response.data);
  });

  @override
  Future<PairingCodeStatusModel> checkCode(String id) => guardApiCall(() async {
    final response = await _dio.get<Object?>(
      '$codesPath/${Uri.encodeComponent(id)}',
    );
    return PairingCodeStatusModel.fromJson(response.data);
  });

  @override
  Future<bool> inspectCode(String code) => guardApiCall(() async {
    final response = await _dio.post<Object?>(
      inspectPath,
      data: {'code': code},
    );
    final data = response.data;
    if (data is Map && data['attached'] is bool) {
      return data['attached'] as bool;
    }
    throw const ParsingException('unexpected inspect response');
  });

  @override
  Future<ParentProfileSummaryModel> claimCode({
    required String code,
    required ClaimIntent intent,
    String? displayName,
    String? parentProfileId,
  }) => guardApiCall(() async {
    final response = await _dio.post<Object?>(
      claimPath,
      data: {
        'code': code,
        'intent': intent.wireName,
        'display_name': ?displayName,
        'parent_profile_id': ?parentProfileId,
      },
    );
    final data = response.data;
    return ParentProfileSummaryModel.fromJson(
      data is Map ? data['parent_profile'] : null,
    );
  });

  @override
  Future<String?> fetchAttachedProfileId() => guardApiCall(() async {
    final response = await _dio.get<Object?>(mePath);
    final data = response.data;
    if (data is Map && data['device'] is Map) {
      final id = (data['device'] as Map)['parent_profile_id'];
      return id is String && id.isNotEmpty ? id : null;
    }
    throw const ParsingException('unexpected device response');
  });
}
