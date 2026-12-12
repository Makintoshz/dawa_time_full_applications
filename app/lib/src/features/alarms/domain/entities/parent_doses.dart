import 'package:equatable/equatable.dart';

import '../../../medicines/domain/entities/calendar_date.dart';
import 'dose_slot.dart';

final class HomeSlot extends Equatable {
  const HomeSlot({
    required this.slot,
    required this.hour,
    required this.minute,
    required this.past,
  });

  final DoseSlot slot;
  final int hour;
  final int minute;
  final bool past;

  @override
  List<Object?> get props => [slot, hour, minute, past];
}

final class ParentDoses extends Equatable {
  const ParentDoses({
    required this.next,
    required this.nextIsLaterDay,
    this.nextLaterDate,
    required this.today,
    this.photoPaths = const {},
    this.refreshAt,
  });

  static const ParentDoses empty = ParentDoses(
    next: null,
    nextIsLaterDay: false,
    today: [],
  );

  final HomeSlot? next;
  final bool nextIsLaterDay;

  final CalendarDate? nextLaterDate;
  final List<HomeSlot> today;
  final Map<String, String> photoPaths;
  final DateTime? refreshAt;

  String? photoPathOf(DoseSlot slot) {
    for (final medicine in slot.medicines) {
      final photoId = medicine.photoId;
      final path = photoId == null ? null : photoPaths[photoId];
      if (path != null) return path;
    }
    return null;
  }

  @override
  List<Object?> get props => [
    next,
    nextIsLaterDay,
    nextLaterDate,
    today,
    photoPaths,
    refreshAt,
  ];
}
