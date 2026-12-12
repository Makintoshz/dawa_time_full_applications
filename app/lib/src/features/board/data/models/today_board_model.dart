import '../../../../core/error/exceptions.dart';
import '../../domain/entities/dose_status.dart';
import '../../domain/entities/today_board.dart';
import '../../domain/entities/today_summary.dart';

abstract final class TodayBoardModel {
  static TodayBoard fromJson(Object? json) {
    if (json is Map) {
      final date = json['date'];
      final timezone = json['timezone'];
      final doses = json['doses'];
      if (date is String && timezone is String && doses is List) {
        return TodayBoard(
          date: date,
          timezone: timezone,
          doses: List.unmodifiable(doses.map(_dose)),
        );
      }
    }
    throw const ParsingException('unexpected board');
  }

  static BoardDose _dose(Object? json) {
    if (json is Map) {
      final eventId = json['event_id'];
      final medicineId = json['medicine_id'];
      final name = json['name'];
      final dose = json['dose'];
      final hasPhoto = json['has_photo'];
      final time = json['time'];
      final scheduledAt = _utc(json['scheduled_at']);
      final status = DoseStatus.tryParse(json['status']);
      final rawTakenAt = json['taken_at'];
      final takenAt = rawTakenAt == null ? null : _utc(rawTakenAt);
      if (eventId is String &&
          eventId.isNotEmpty &&
          medicineId is String &&
          medicineId.isNotEmpty &&
          name is String &&
          dose is String &&
          hasPhoto is bool &&
          time is String &&
          scheduledAt != null &&
          status != null &&
          (rawTakenAt == null || takenAt != null)) {
        return BoardDose(
          eventId: eventId,
          medicineId: medicineId,
          name: name,
          dose: dose,
          hasPhoto: hasPhoto,
          time: time,
          scheduledAt: scheduledAt,
          status: status,
          takenAt: takenAt,
        );
      }
    }
    throw const ParsingException('unexpected board dose');
  }

  static DateTime? _utc(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toUtc() : null;
}

abstract final class TodaySummaryModel {
  static TodaySummary? tryParse(Object? json) {
    if (json is! Map) return null;
    final taken = json['taken'];
    final total = json['total'];
    final rawWorst = json['worst'];
    final worst = DoseStatus.tryParse(rawWorst);
    if (taken is! int || total is! int || taken < 0 || total < taken) {
      return null;
    }
    if (rawWorst != null && worst == null) return null;
    if ((total == 0) != (worst == null)) return null;
    return TodaySummary(taken: taken, total: total, worst: worst);
  }
}
