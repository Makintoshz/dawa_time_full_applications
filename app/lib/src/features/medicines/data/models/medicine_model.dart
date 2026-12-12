import '../../../../core/error/exceptions.dart';
import '../../domain/entities/calendar_date.dart';
import '../../domain/entities/food_relation.dart';
import '../../domain/entities/medicine.dart';
import '../../domain/entities/medicine_draft.dart';

abstract final class MedicineModel {
  static Medicine fromJson(Object? json, {String? profileId}) {
    if (json is! Map) throw const ParsingException('medicine is not an object');
    final id = json['id'];
    final name = json['name'];
    final dose = json['dose'];
    final owner = json['parent_profile_id'] ?? profileId;
    final start = CalendarDate.tryParse(json['start_date']);
    final rawEnd = json['end_date'];
    final end = rawEnd == null ? null : CalendarDate.tryParse(rawEnd);
    final times = json['dose_times'];
    final photoId = json['photo_id'];
    final paused = json['paused'] ?? false;
    if (id is! String ||
        name is! String ||
        dose is! String ||
        owner is! String ||
        start == null ||
        (rawEnd != null && end == null) ||
        times is! List ||
        (photoId != null && photoId is! String) ||
        paused is! bool) {
      throw const ParsingException('unexpected medicine shape');
    }
    final doseTimes = times.map((t) => '$t').toList()..sort();
    return Medicine(
      id: id,
      profileId: owner,
      name: name,
      dose: dose,
      foodRelation: FoodRelation.fromApi(json['food_relation']),
      startDate: start,
      endDate: end,
      doseTimes: List.unmodifiable(doseTimes),
      photoId: photoId as String?,
      paused: paused,
    );
  }

  static Map<String, Object?> draftToJson(MedicineDraft draft) => {
    'name': draft.name.trim(),
    'dose': draft.dose.trim(),
    'food_relation': draft.foodRelation.apiValue,
    'start_date': draft.startDate.toApi(),
    'end_date': draft.endDate?.toApi(),
    'dose_times': draft.doseTimes,
  };
}
