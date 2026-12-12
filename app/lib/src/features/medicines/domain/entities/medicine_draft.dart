import 'package:equatable/equatable.dart';

import 'calendar_date.dart';
import 'food_relation.dart';
import 'medicine.dart';

final class MedicineDraft extends Equatable {
  const MedicineDraft({
    required this.profileId,
    required this.startDate,
    this.id,
    this.name = '',
    this.dose = '',
    this.foodRelation = FoodRelation.any,
    this.endDate,
    this.doseTimes = const [],
  });

  factory MedicineDraft.empty({
    required String profileId,
    required CalendarDate today,
  }) => MedicineDraft(profileId: profileId, startDate: today);

  factory MedicineDraft.fromMedicine(Medicine medicine) => MedicineDraft(
    id: medicine.id,
    profileId: medicine.profileId,
    name: medicine.name,
    dose: medicine.dose,
    foodRelation: medicine.foodRelation,
    startDate: medicine.startDate,
    endDate: medicine.endDate,
    doseTimes: medicine.doseTimes,
  );

  final String? id;
  final String profileId;
  final String name;
  final String dose;
  final FoodRelation foodRelation;
  final CalendarDate startDate;
  final CalendarDate? endDate;
  final List<String> doseTimes;

  bool get isNew => id == null;

  MedicineDraft copyWith({
    String? name,
    String? dose,
    FoodRelation? foodRelation,
    CalendarDate? startDate,
    CalendarDate? Function()? endDate,
    List<String>? doseTimes,
  }) => MedicineDraft(
    id: id,
    profileId: profileId,
    name: name ?? this.name,
    dose: dose ?? this.dose,
    foodRelation: foodRelation ?? this.foodRelation,
    startDate: startDate ?? this.startDate,
    endDate: endDate == null ? this.endDate : endDate(),
    doseTimes: doseTimes ?? this.doseTimes,
  );

  @override
  List<Object?> get props => [
    id,
    profileId,
    name,
    dose,
    foodRelation,
    startDate,
    endDate,
    doseTimes,
  ];
}

enum MedicineField { name, dose, doseTimes, endDate }

enum MedicineFieldError {
  required,
  tooLong,
  timesRequired,
  timesTooMany,
  timesDuplicate,
  endBeforeStart,
}

abstract final class MedicineRules {
  static const int maxTextLength = 100;
  static const int maxDoseTimes = 12;
}

Map<MedicineField, MedicineFieldError> validateMedicineDraft(
  MedicineDraft draft,
) {
  final errors = <MedicineField, MedicineFieldError>{};

  MedicineFieldError? text(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return MedicineFieldError.required;
    if (trimmed.runes.length > MedicineRules.maxTextLength) {
      return MedicineFieldError.tooLong;
    }
    return null;
  }

  final name = text(draft.name);
  if (name != null) errors[MedicineField.name] = name;
  final dose = text(draft.dose);
  if (dose != null) errors[MedicineField.dose] = dose;

  if (draft.doseTimes.isEmpty) {
    errors[MedicineField.doseTimes] = MedicineFieldError.timesRequired;
  } else if (draft.doseTimes.toSet().length != draft.doseTimes.length) {
    errors[MedicineField.doseTimes] = MedicineFieldError.timesDuplicate;
  } else if (draft.doseTimes.length > MedicineRules.maxDoseTimes) {
    errors[MedicineField.doseTimes] = MedicineFieldError.timesTooMany;
  }

  final end = draft.endDate;
  if (end != null && end.isBefore(draft.startDate)) {
    errors[MedicineField.endDate] = MedicineFieldError.endBeforeStart;
  }

  return errors;
}
