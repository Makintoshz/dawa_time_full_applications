import 'package:equatable/equatable.dart';

import '../../../board/domain/entities/today_summary.dart';

final class ParentProfileSummary extends Equatable {
  const ParentProfileSummary({
    required this.id,
    required this.displayName,
    this.today,
  });

  final String id;
  final String displayName;

  final TodaySummary? today;

  @override
  List<Object?> get props => [id, displayName, today];
}
