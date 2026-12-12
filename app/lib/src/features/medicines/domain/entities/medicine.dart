import 'package:equatable/equatable.dart';

import 'calendar_date.dart';
import 'food_relation.dart';

final class Medicine extends Equatable {
  const Medicine({
    required this.id,
    required this.profileId,
    required this.name,
    required this.dose,
    required this.foodRelation,
    required this.startDate,
    required this.doseTimes,
    this.endDate,
    this.photoId,
    this.paused = false,
  });

  final String id;
  final String profileId;
  final String name;
  final String dose;
  final FoodRelation foodRelation;
  final CalendarDate startDate;
  final CalendarDate? endDate;
  final List<String> doseTimes;

  final String? photoId;

  final bool paused;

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
    photoId,
    paused,
  ];
}
