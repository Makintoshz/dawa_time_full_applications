import 'dart:typed_data';

import 'package:app/src/core/error/exceptions.dart';
import 'package:dio/dio.dart';
import 'package:app/src/features/sync/data/datasources/sync_remote_datasource.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/fake_dio.dart';
import '../../../../helpers/mocks.dart';

Map<String, Object?> snapshotJson() => {
  'id': '01JPROFILEA',
  'display_name': 'الوالدة',
  'timezone': 'Asia/Riyadh',
  'sync_version': 5,
  'medicines': [
    {
      'id': '01JMEDICINE1',
      'name': 'دواء الضغط',
      'dose': 'حبة واحدة',
      'food_relation': 'any',
      'start_date': '2026-12-06',
      'end_date': null,
      'dose_times': ['20:00', '08:00'],
    },
    {
      'id': '01JMEDICINE2',
      'name': 'فيتامين د',
      'dose': 'حبتين',
      'food_relation': 'after',
      'start_date': '2026-12-06',
      'end_date': '2026-12-31',
      'dose_times': ['09:30'],
    },
  ],
};

void main() {
  test(
    'GET /parent/snapshot reports the zone and reads the unwrapped snapshot',
    () async {
      final fake = fakeDio(200, snapshotJson());

      final snapshot = await SyncRemoteDataSourceImpl(fake.dio)
          .fetchSnapshot(timezone: 'Asia/Dubai');

      expect(fake.adapter.lastRequest!.method, 'GET');
      expect(fake.adapter.lastRequest!.path, '/parent/snapshot');
      expect(fake.adapter.lastRequest!.queryParameters, {
        'timezone': 'Asia/Dubai',
      });
      expect(snapshot, tSnapshot5);
    },
  );

  test('no zone → no query', () async {
    final fake = fakeDio(200, snapshotJson());

    await SyncRemoteDataSourceImpl(fake.dio).fetchSnapshot();

    expect(fake.adapter.lastRequest!.queryParameters, isEmpty);
  });

  test('an unexpected shape is a parsing error', () async {
    final fake = fakeDio(200, {'data': snapshotJson()});

    expect(
      () => SyncRemoteDataSourceImpl(fake.dio).fetchSnapshot(),
      throwsA(isA<ParsingException>()),
    );
  });

  test('POST /parent/sync-ack sends the version', () async {
    final fake = fakeDio(204);

    await SyncRemoteDataSourceImpl(fake.dio).acknowledge(5);

    expect(fake.adapter.lastRequest!.method, 'POST');
    expect(fake.adapter.lastRequest!.path, '/parent/sync-ack');
    expect(fake.adapter.lastRequest!.data, {'version': 5});
  });

  test('a 422 ack is a validation error', () async {
    final fake = fakeDio(422, {
      'error': {
        'code': 'validation_failed',
        'message': 'x',
        'fields': {
          'version': ['too high'],
        },
      },
    });

    expect(
      () => SyncRemoteDataSourceImpl(fake.dio).acknowledge(9),
      throwsA(isA<ValidationException>()),
    );
  });

  test('downloads a photo with GET /medicines/{id}/photo as bytes', () async {
    final bytes = Uint8List.fromList([0xFF, 0xD8, 7, 0xFF, 0xD9]);
    final fake = bytesDio(200, bytes);

    final result = await SyncRemoteDataSourceImpl(fake.dio)
        .downloadPhoto('01JMEDICINE1');

    expect(fake.adapter.lastRequest!.method, 'GET');
    expect(fake.adapter.lastRequest!.path, '/medicines/01JMEDICINE1/photo');
    expect(fake.adapter.lastRequest!.responseType, ResponseType.bytes);
    expect(result, bytes);
  });

  test('a photo 404 becomes NotFoundException', () async {
    final fake = bytesDio(404, const [], contentType: 'application/json');
    expect(
      () => SyncRemoteDataSourceImpl(fake.dio).downloadPhoto('x'),
      throwsA(isA<NotFoundException>()),
    );
  });
}
