import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';

import '../../../../core/network/dio_client.dart';
import '../../domain/entities/parent_snapshot.dart';
import '../models/parent_snapshot_model.dart';

abstract interface class SyncRemoteDataSource {
  Future<ParentSnapshot> fetchSnapshot({String? timezone});

  Future<void> acknowledge(int version);

  Future<Uint8List> downloadPhoto(String medicineId);
}

final class SyncRemoteDataSourceImpl implements SyncRemoteDataSource {
  const SyncRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  static const String snapshotPath = '/parent/snapshot';
  static const String ackPath = '/parent/sync-ack';

  static String photoPath(String medicineId) =>
      '/medicines/${Uri.encodeComponent(medicineId)}/photo';

  @override
  Future<ParentSnapshot> fetchSnapshot({String? timezone}) =>
      guardApiCall(() async {
        final response = await _dio.get<Object?>(
          snapshotPath,
          queryParameters: timezone == null || timezone.isEmpty
              ? null
              : {'timezone': timezone},
        );
        return ParentSnapshotModel.fromJson(response.data);
      });

  @override
  Future<void> acknowledge(int version) => guardApiCall(() async {
    await _dio.post<Object?>(ackPath, data: {'version': version});
  });

  @override
  Future<Uint8List> downloadPhoto(String medicineId) => guardApiCall(() async {
    final response = await _dio.get<List<int>>(
      photoPath(medicineId),
      options: Options(
        responseType: ResponseType.bytes,
        headers: const {'Accept': 'image/jpeg'},
      ),
    );
    final data = response.data;
    if (data == null || data.isEmpty) {
      throw const ParsingException('empty photo');
    }
    return data is Uint8List ? data : Uint8List.fromList(data);
  });
}
