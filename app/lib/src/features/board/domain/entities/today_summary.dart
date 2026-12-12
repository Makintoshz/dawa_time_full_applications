import 'package:equatable/equatable.dart';

import 'dose_status.dart';

final class TodaySummary extends Equatable {
  const TodaySummary({required this.taken, required this.total, this.worst});

  final int taken;
  final int total;
  final DoseStatus? worst;

  @override
  List<Object?> get props => [taken, total, worst];
}
