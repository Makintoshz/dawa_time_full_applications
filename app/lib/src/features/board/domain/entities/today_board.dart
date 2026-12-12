import 'package:equatable/equatable.dart';

import 'dose_status.dart';

final class BoardDose extends Equatable {
  const BoardDose({
    required this.eventId,
    required this.medicineId,
    required this.name,
    required this.dose,
    required this.hasPhoto,
    required this.time,
    required this.scheduledAt,
    required this.status,
    this.takenAt,
  });

  final String eventId;
  final String medicineId;
  final String name;
  final String dose;
  final bool hasPhoto;

  final String time;

  final DateTime scheduledAt;
  final DoseStatus status;

  final DateTime? takenAt;

  @override
  List<Object?> get props => [
    eventId,
    medicineId,
    name,
    dose,
    hasPhoto,
    time,
    scheduledAt,
    status,
    takenAt,
  ];
}

final class TodayBoard extends Equatable {
  const TodayBoard({
    required this.date,
    required this.timezone,
    required this.doses,
  });

  final String date;
  final String timezone;
  final List<BoardDose> doses;

  @override
  List<Object?> get props => [date, timezone, doses];
}
