import 'package:equatable/equatable.dart';

final class PendingConfirmation extends Equatable {
  const PendingConfirmation({
    required this.medicineId,
    required this.scheduledAt,
    required this.takenAt,
  });

  final String medicineId;

  final DateTime scheduledAt;

  final DateTime takenAt;

  @override
  List<Object?> get props => [medicineId, scheduledAt, takenAt];
}
