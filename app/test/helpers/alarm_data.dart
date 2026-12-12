import 'package:app/src/features/medicines/domain/entities/calendar_date.dart';
import 'package:app/src/features/medicines/domain/entities/food_relation.dart';
import 'package:app/src/features/medicines/domain/entities/medicine.dart';
import 'package:app/src/features/sync/domain/entities/parent_snapshot.dart';

const tAlarmProfile = '01JPROFILEA';

Medicine alarmMedicine(
  String id, {
  List<String> times = const ['08:00'],
  CalendarDate start = const CalendarDate(2026, 12, 1),
  CalendarDate? end,
  String? name,
  String dose = 'حبة واحدة',
  String? photoId,
}) => Medicine(
  id: id,
  profileId: tAlarmProfile,
  name: name ?? 'دواء $id',
  dose: dose,
  foodRelation: FoodRelation.any,
  startDate: start,
  endDate: end,
  doseTimes: times,
  photoId: photoId,
);

ParentSnapshot alarmSnapshot(
  List<Medicine> medicines, {
  String timezone = 'Asia/Riyadh',
  int version = 1,
}) => ParentSnapshot(
  profileId: tAlarmProfile,
  displayName: 'الوالدة',
  timezone: timezone,
  version: version,
  medicines: medicines,
);
