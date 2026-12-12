import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/features/medicines/data/models/medicine_model.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _json([Map<String, Object?> extra = const {}]) => {
  'id': '01JMEDICINE1',
  'parent_profile_id': '01JPROFILEA',
  'name': 'n',
  'dose': 'd',
  'food_relation': 'any',
  'start_date': '2026-12-06',
  'end_date': null,
  'dose_times': ['08:00'],
  ...extra,
};

void main() {
  test('photo_id: a string is kept; absent or null is null', () {
    expect(
      MedicineModel.fromJson(_json({'photo_id': '01jphoto0000000000000000aa'}))
          .photoId,
      '01jphoto0000000000000000aa',
    );
    expect(MedicineModel.fromJson(_json({'photo_id': null})).photoId, isNull);
    expect(MedicineModel.fromJson(_json()).photoId, isNull);
  });

  test('a non-string photo_id is a parsing error', () {
    expect(
      () => MedicineModel.fromJson(_json({'photo_id': 42})),
      throwsA(isA<ParsingException>()),
    );
  });

  test('paused: a bool is kept; absent means active; anything else is a parsing error', () {
    expect(MedicineModel.fromJson(_json({'paused': true})).paused, isTrue);
    expect(MedicineModel.fromJson(_json({'paused': false})).paused, isFalse);
    expect(MedicineModel.fromJson(_json()).paused, isFalse);
    expect(
      () => MedicineModel.fromJson(_json({'paused': 'yes'})),
      throwsA(isA<ParsingException>()),
    );
    expect(
      () => MedicineModel.fromJson(_json({'paused': 1})),
      throwsA(isA<ParsingException>()),
    );
  });
}
