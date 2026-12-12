import 'package:equatable/equatable.dart';

import '../../../medicines/domain/entities/medicine.dart';

final class DoseSlot extends Equatable {
  const DoseSlot({
    required this.profileId,
    required this.scheduledAt,
    required this.medicines,
  });

  final String profileId;
  final DateTime scheduledAt;
  final List<Medicine> medicines;

  @override
  List<Object?> get props => [profileId, scheduledAt, medicines];
}
