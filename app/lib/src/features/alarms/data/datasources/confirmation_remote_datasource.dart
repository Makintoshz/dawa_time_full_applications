import 'package:dio/dio.dart';

import '../../../../core/alarm/alarm_ring_id.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/pending_confirmation.dart';

abstract interface class ConfirmationRemoteDataSource {
  Future<void> confirm(List<PendingConfirmation> confirmations);
}

final class ConfirmationRemoteDataSourceImpl
    implements ConfirmationRemoteDataSource {
  const ConfirmationRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  static const String confirmPath = '/parent/doses/confirm';

  @override
  Future<void> confirm(List<PendingConfirmation> confirmations) =>
      guardApiCall(() async {
        await _dio.post<Object?>(
          confirmPath,
          data: {
            'confirmations': [
              for (final confirmation in confirmations)
                {
                  'medicine_id': confirmation.medicineId,
                  'scheduled_at': utcIso(confirmation.scheduledAt),
                  'taken_at': utcIso(confirmation.takenAt),
                },
            ],
          },
        );
      });
}
