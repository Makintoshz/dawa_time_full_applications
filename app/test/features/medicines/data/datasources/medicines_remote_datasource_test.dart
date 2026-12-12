import 'dart:convert';
import 'dart:typed_data';

import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/features/medicines/data/datasources/medicines_remote_datasource.dart';
import 'package:app/src/features/medicines/domain/entities/calendar_date.dart';
import 'package:app/src/features/medicines/domain/entities/food_relation.dart';
import 'package:app/src/features/medicines/domain/entities/medicine_draft.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/fake_dio.dart';
import '../../../../helpers/mocks.dart';

Map<String, Object?> _json({
  String id = '01JMEDICINE1',
  List<String> times = const ['20:00', '08:00'],
}) => {
  'id': id,
  'parent_profile_id': '01JPROFILEA',
  'name': 'دواء الضغط',
  'dose': 'حبة واحدة',
  'food_relation': 'any',
  'start_date': '2026-12-06',
  'end_date': null,
  'dose_times': times,
  'updated_at': '2026-12-06T08:00:00Z',
};

void main() {
  final draft = MedicineDraft(
    profileId: '01JPROFILEA',
    startDate: tToday,
    name: '  دواء الضغط ',
    dose: 'حبة واحدة',
    foodRelation: FoodRelation.after,
    endDate: const CalendarDate(2026, 12, 31),
    doseTimes: const ['08:00', '21:00'],
  );

  test('lists GET /parent-profiles/{id}/medicines', () async {
    final fake = fakeDio(200, {
      'data': [_json(), _json(id: 'b')],
    });

    final medicines = await MedicinesRemoteDataSourceImpl(fake.dio)
        .fetchMedicines('01JPROFILEA');

    expect(fake.adapter.lastRequest!.method, 'GET');
    expect(
      fake.adapter.lastRequest!.path,
      '/parent-profiles/01JPROFILEA/medicines',
    );
    expect(medicines.map((m) => m.id), ['01JMEDICINE1', 'b']);
    expect(medicines.first, tMedicine);
  });

  test('creates with POST and the full body', () async {
    final fake = fakeDio(201, {
      'data': _json(times: ['08:00', '21:00']),
    });

    final medicine = await MedicinesRemoteDataSourceImpl(fake.dio)
        .createMedicine(draft);

    final request = fake.adapter.lastRequest!;
    expect(request.method, 'POST');
    expect(request.path, '/parent-profiles/01JPROFILEA/medicines');
    expect(request.data, {
      'name': 'دواء الضغط',
      'dose': 'حبة واحدة',
      'food_relation': 'after',
      'start_date': '2026-12-06',
      'end_date': '2026-12-31',
      'dose_times': ['08:00', '21:00'],
    });
    expect(medicine.doseTimes, ['08:00', '21:00']);
  });

  test(
    'updates with PUT /medicines/{id}; a null end date is sent as null',
    () async {
      final fake = fakeDio(200, {'data': _json()});
      final edit = MedicineDraft.fromMedicine(tMedicine);

      await MedicinesRemoteDataSourceImpl(fake.dio).updateMedicine(edit);

      final request = fake.adapter.lastRequest!;
      expect(request.method, 'PUT');
      expect(request.path, '/medicines/01JMEDICINE1');
      expect((request.data as Map)['end_date'], isNull);
      expect((request.data as Map).containsKey('end_date'), isTrue);
    },
  );

  test(
    '422 carries the field errors; 404 and 5xx map to their exceptions',
    () async {
      final invalid = fakeDio(422, {
        'error': {
          'code': 'validation_failed',
          'message': 'x',
          'fields': {
            'name': ['required'],
          },
        },
      });
      await expectLater(
        MedicinesRemoteDataSourceImpl(invalid.dio).createMedicine(draft),
        throwsA(
          isA<ValidationException>().having(
            (e) => e.fieldErrors.keys,
            'fields',
            ['name'],
          ),
        ),
      );
      final missing = fakeDio(404, {
        'error': {'code': 'not_found', 'message': 'x'},
      });
      await expectLater(
        MedicinesRemoteDataSourceImpl(missing.dio).fetchMedicines('x'),
        throwsA(isA<NotFoundException>()),
      );
      final broken = fakeDio(500, {
        'error': {'code': 'server_error', 'message': 'x'},
      });
      await expectLater(
        MedicinesRemoteDataSourceImpl(broken.dio).fetchMedicines('x'),
        throwsA(isA<ServerException>()),
      );
    },
  );

  test('an unexpected shape is a parsing exception', () async {
    final fake = fakeDio(200, {
      'data': [
        {'id': 1},
      ],
    });
    await expectLater(
      MedicinesRemoteDataSourceImpl(fake.dio).fetchMedicines('x'),
      throwsA(isA<ParsingException>()),
    );
  });

  group('photo', () {
    test('uploads POST /medicines/{id}/photo as multipart `photo`, photo.jpg, image/jpeg', () async {
      final fake = fakeDio(200, {
        'data': {..._json(), 'photo_id': '01jphoto0000000000000000aa'},
      });

      final medicine = await MedicinesRemoteDataSourceImpl(fake.dio)
          .uploadPhoto('01JMEDICINE1', tJpeg);

      final request = fake.adapter.lastRequest!;
      expect(request.method, 'POST');
      expect(request.path, '/medicines/01JMEDICINE1/photo');
      expect(
        request.headers[Headers.contentTypeHeader],
        startsWith('multipart/form-data; boundary='),
      );
      final form = request.data as FormData;
      final file = form.files.single;
      expect(file.key, 'photo');
      expect(file.value.filename, 'photo.jpg');
      expect(file.value.contentType.toString(), 'image/jpeg');
      expect(file.value.length, tJpeg.length);
      expect(medicine.photoId, '01jphoto0000000000000000aa');
    });

    test('an upload 422 photo_unreadable becomes an exception', () async {
      final fake = fakeDio(422, {
        'error': {'code': 'photo_unreadable', 'message': 'x'},
      });
      expect(
        () =>
            MedicinesRemoteDataSourceImpl(fake.dio)
                .uploadPhoto('01JMEDICINE1', tJpeg),
        throwsA(isA<Exception>()),
      );
    });

    test('fetches GET /medicines/{id}/photo as bytes', () async {
      final bytes = Uint8List.fromList([0xFF, 0xD8, 0, 1, 2, 0xFF, 0xD9]);
      final fake = bytesDio(200, bytes);

      final result = await MedicinesRemoteDataSourceImpl(fake.dio)
          .fetchPhoto('01JMEDICINE1');

      expect(fake.adapter.lastRequest!.method, 'GET');
      expect(fake.adapter.lastRequest!.path, '/medicines/01JMEDICINE1/photo');
      expect(fake.adapter.lastRequest!.responseType, ResponseType.bytes);
      expect(result, bytes);
    });

    test('a 404 photo becomes NotFoundException', () async {
      final fake = bytesDio(
        404,
        utf8.encode('{"error":{"code":"not_found","message":"x"}}'),
        contentType: 'application/json',
      );
      expect(
        () =>
            MedicinesRemoteDataSourceImpl(fake.dio).fetchPhoto('01JMEDICINE1'),
        throwsA(isA<NotFoundException>()),
      );
    });
  });

  group('pause, resume, delete', () {
    test(
      'pause POSTs /medicines/{id}/pause and answers the paused medicine',
      () async {
        final fake = fakeDio(200, {
          'data': {..._json(), 'paused': true},
        });

        final medicine = await MedicinesRemoteDataSourceImpl(fake.dio)
            .pauseMedicine('01JMEDICINE1');

        expect(fake.adapter.lastRequest!.method, 'POST');
        expect(fake.adapter.lastRequest!.path, '/medicines/01JMEDICINE1/pause');
        expect(medicine.paused, isTrue);
      },
    );

    test('resume POSTs /medicines/{id}/resume', () async {
      final fake = fakeDio(200, {
        'data': {..._json(), 'paused': false},
      });

      final medicine = await MedicinesRemoteDataSourceImpl(fake.dio)
          .resumeMedicine('01JMEDICINE1');

      expect(fake.adapter.lastRequest!.method, 'POST');
      expect(fake.adapter.lastRequest!.path, '/medicines/01JMEDICINE1/resume');
      expect(medicine.paused, isFalse);
    });

    test('delete sends DELETE /medicines/{id} and accepts a 204', () async {
      final fake = fakeDio(204);

      await MedicinesRemoteDataSourceImpl(fake.dio)
          .deleteMedicine('01JMEDICINE1');

      expect(fake.adapter.lastRequest!.method, 'DELETE');
      expect(fake.adapter.lastRequest!.path, '/medicines/01JMEDICINE1');
    });

    test('a 404 becomes NotFoundException', () async {
      final fake = fakeDio(404, {
        'error': {'code': 'not_found', 'message': 'x'},
      });
      final source = MedicinesRemoteDataSourceImpl(fake.dio);

      expect(
        () => source.pauseMedicine('x'),
        throwsA(isA<NotFoundException>()),
      );
      expect(
        () => source.resumeMedicine('x'),
        throwsA(isA<NotFoundException>()),
      );
      expect(
        () => source.deleteMedicine('x'),
        throwsA(isA<NotFoundException>()),
      );
    });
  });
}
