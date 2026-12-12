import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/features/alarms/data/datasources/confirmation_remote_datasource.dart';
import 'package:app/src/features/alarms/domain/entities/pending_confirmation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/fake_dio.dart';

void main() {
  final rows = [
    PendingConfirmation(
      medicineId: 'm1',
      scheduledAt: DateTime.utc(2026, 12, 7, 5),
      takenAt: DateTime.utc(2026, 12, 7, 5, 2, 13),
    ),
    PendingConfirmation(
      medicineId: 'm2',
      scheduledAt: DateTime.utc(2026, 12, 7, 5).toLocal(),
      takenAt: DateTime.utc(2026, 12, 7, 5, 2, 13),
    ),
  ];

  test('POSTs /parent/doses/confirm with the confirm body', () async {
    final fake = fakeDio(200, {'accepted': [], 'ignored': []});

    await ConfirmationRemoteDataSourceImpl(fake.dio).confirm(rows);

    final request = fake.adapter.lastRequest!;
    expect(request.method, 'POST');
    expect(request.path, '/parent/doses/confirm');
    expect(request.data, {
      'confirmations': [
        {
          'medicine_id': 'm1',
          'scheduled_at': '2026-12-07T05:00:00Z',
          'taken_at': '2026-12-07T05:02:13Z',
        },
        {
          'medicine_id': 'm2',
          'scheduled_at': '2026-12-07T05:00:00Z',
          'taken_at': '2026-12-07T05:02:13Z',
        },
      ],
    });
  });

  test('non-2xx answers throw', () async {
    await expectLater(
      ConfirmationRemoteDataSourceImpl(fakeDio(500).dio).confirm(rows),
      throwsA(isA<ServerException>()),
    );
    await expectLater(
      ConfirmationRemoteDataSourceImpl(
        fakeDio(422, {
          'error': {'code': 'validation_failed'},
        }).dio,
      ).confirm(rows),
      throwsA(isA<ValidationException>()),
    );
    await expectLater(
      ConfirmationRemoteDataSourceImpl(
        fakeDio(404, {
          'error': {'code': 'not_found'},
        }).dio,
      ).confirm(rows),
      throwsA(isA<NotFoundException>()),
    );
  });
}
