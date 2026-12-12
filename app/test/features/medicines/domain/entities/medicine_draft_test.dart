import 'package:app/src/features/medicines/domain/entities/calendar_date.dart';
import 'package:app/src/features/medicines/domain/entities/food_relation.dart';
import 'package:app/src/features/medicines/domain/entities/medicine_draft.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../helpers/mocks.dart';

void main() {
  final valid = MedicineDraft(
    profileId: 'p',
    startDate: tToday,
    name: 'دواء الضغط',
    dose: 'حبة واحدة',
    doseTimes: const ['08:00', '20:00'],
  );

  test('a new draft starts today with food «any» and no times', () {
    final draft = MedicineDraft.empty(profileId: 'p', today: tToday);
    expect(draft.startDate, tToday);
    expect(draft.foodRelation, FoodRelation.any);
    expect(draft.endDate, isNull);
    expect(draft.doseTimes, isEmpty);
    expect(draft.isNew, isTrue);
  });

  test('a valid draft has no errors', () {
    expect(validateMedicineDraft(valid), isEmpty);
    expect(
      validateMedicineDraft(valid.copyWith(endDate: () => tToday)),
      isEmpty,
    );
    expect(
      validateMedicineDraft(
        valid.copyWith(doseTimes: List.generate(12, (h) => '${10 + h}:00')),
      ),
      isEmpty,
    );
  });

  test('empty or blank name and dose are required', () {
    expect(validateMedicineDraft(valid.copyWith(name: '   ', dose: '')), {
      MedicineField.name: MedicineFieldError.required,
      MedicineField.dose: MedicineFieldError.required,
    });
  });

  test('more than 100 characters (code points, trimmed) is too long', () {
    expect(
      validateMedicineDraft(valid.copyWith(dose: ' ${'ب' * 100} ')),
      isEmpty,
    );
    expect(validateMedicineDraft(valid.copyWith(dose: 'ب' * 101)), {
      MedicineField.dose: MedicineFieldError.tooLong,
    });
    expect(validateMedicineDraft(valid.copyWith(name: '💊' * 101)), {
      MedicineField.name: MedicineFieldError.tooLong,
    });
  });

  test('dose times: none, 13, duplicate', () {
    expect(validateMedicineDraft(valid.copyWith(doseTimes: [])), {
      MedicineField.doseTimes: MedicineFieldError.timesRequired,
    });
    expect(
      validateMedicineDraft(
        valid.copyWith(doseTimes: List.generate(13, (h) => '${10 + h}:00')),
      ),
      {MedicineField.doseTimes: MedicineFieldError.timesTooMany},
    );
    expect(
      validateMedicineDraft(valid.copyWith(doseTimes: ['08:00', '08:00'])),
      {MedicineField.doseTimes: MedicineFieldError.timesDuplicate},
    );
  });

  test('end before start is refused', () {
    expect(
      validateMedicineDraft(
        valid.copyWith(endDate: () => const CalendarDate(2026, 12, 5)),
      ),
      {MedicineField.endDate: MedicineFieldError.endBeforeStart},
    );
  });

  test('CalendarDate parses and prints YYYY-MM-DD', () {
    expect(CalendarDate.tryParse('2026-01-09'), const CalendarDate(2026, 1, 9));
    expect(const CalendarDate(2026, 1, 9).toApi(), '2026-01-09');
    expect(CalendarDate.tryParse('2026-1-9'), isNull);
    expect(CalendarDate.tryParse(null), isNull);
  });
}
