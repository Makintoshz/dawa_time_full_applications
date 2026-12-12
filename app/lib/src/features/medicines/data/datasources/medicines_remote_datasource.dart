import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/medicine.dart';
import '../../domain/entities/medicine_draft.dart';
import '../models/medicine_model.dart';

abstract interface class MedicinesRemoteDataSource {
  Future<List<Medicine>> fetchMedicines(String profileId);

  Future<Medicine> createMedicine(MedicineDraft draft);

  Future<Medicine> updateMedicine(MedicineDraft draft);

  Future<Medicine> uploadPhoto(String medicineId, Uint8List jpeg);

  Future<Uint8List> fetchPhoto(String medicineId);

  Future<Medicine> pauseMedicine(String medicineId);

  Future<Medicine> resumeMedicine(String medicineId);

  Future<void> deleteMedicine(String medicineId);
}

final class MedicinesRemoteDataSourceImpl implements MedicinesRemoteDataSource {
  const MedicinesRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  static String profileMedicinesPath(String profileId) =>
      '/parent-profiles/${Uri.encodeComponent(profileId)}/medicines';

  static String medicinePath(String medicineId) =>
      '/medicines/${Uri.encodeComponent(medicineId)}';

  @override
  Future<List<Medicine>> fetchMedicines(String profileId) => guardApiCall(
    () async {
      final response = await _dio.get<Object?>(profileMedicinesPath(profileId));
      final data = response.data;
      if (data is Map && data['data'] is List) {
        return List.unmodifiable(
          (data['data'] as List).map(MedicineModel.fromJson),
        );
      }
      throw const ParsingException('unexpected medicines response');
    },
  );

  @override
  Future<Medicine> createMedicine(MedicineDraft draft) =>
      guardApiCall(() async {
        final response = await _dio.post<Object?>(
          profileMedicinesPath(draft.profileId),
          data: MedicineModel.draftToJson(draft),
        );
        return _single(response.data);
      });

  @override
  Future<Medicine> updateMedicine(MedicineDraft draft) =>
      guardApiCall(() async {
        final id = draft.id;
        if (id == null) throw const UnknownException('update without an id');
        final response = await _dio.put<Object?>(
          medicinePath(id),
          data: MedicineModel.draftToJson(draft),
        );
        return _single(response.data);
      });

  static String photoPath(String medicineId) =>
      '${medicinePath(medicineId)}/photo';

  static const String photoField = 'photo';
  static const String photoFileName = 'photo.jpg';

  @override
  Future<Medicine> uploadPhoto(String medicineId, Uint8List jpeg) =>
      guardApiCall(() async {
        final form = FormData.fromMap({
          photoField: MultipartFile.fromBytes(
            jpeg,
            filename: photoFileName,
            contentType: DioMediaType('image', 'jpeg'),
          ),
        });
        final response = await _dio.post<Object?>(
          photoPath(medicineId),
          data: form,
        );
        return _single(response.data);
      });

  @override
  Future<Uint8List> fetchPhoto(String medicineId) => guardApiCall(() async {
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

  static String pausePath(String medicineId) =>
      '${medicinePath(medicineId)}/pause';

  static String resumePath(String medicineId) =>
      '${medicinePath(medicineId)}/resume';

  @override
  Future<Medicine> pauseMedicine(String medicineId) => guardApiCall(() async {
    final response = await _dio.post<Object?>(pausePath(medicineId));
    return _single(response.data);
  });

  @override
  Future<Medicine> resumeMedicine(String medicineId) => guardApiCall(() async {
    final response = await _dio.post<Object?>(resumePath(medicineId));
    return _single(response.data);
  });

  @override
  Future<void> deleteMedicine(String medicineId) => guardApiCall(() async {
    await _dio.delete<Object?>(medicinePath(medicineId));
  });

  static Medicine _single(Object? data) {
    if (data is Map && data['data'] is Map) {
      return MedicineModel.fromJson(data['data']);
    }
    throw const ParsingException('unexpected medicine response');
  }
}
