import '../../../../core/error/exceptions.dart';
import '../../../board/data/models/today_board_model.dart';
import '../../../board/domain/entities/today_summary.dart';
import '../../domain/entities/pairing_code.dart';
import '../../domain/entities/pairing_code_status.dart';
import '../../domain/entities/parent_profile_summary.dart';

final class PairingCodeModel {
  const PairingCodeModel({
    required this.id,
    required this.code,
    required this.shortCode,
    required this.expiresAt,
  });

  factory PairingCodeModel.fromJson(Object? json) {
    if (json is Map) {
      final id = json['id'];
      final code = json['code'];
      final shortCode = json['short_code'];
      final expiresAt = DateTime.tryParse('${json['expires_at']}');
      if (id is String &&
          id.isNotEmpty &&
          code is String &&
          code.isNotEmpty &&
          shortCode is String &&
          PairingCode.shortCodeShape.hasMatch(shortCode) &&
          expiresAt != null) {
        return PairingCodeModel(
          id: id,
          code: code,
          shortCode: shortCode,
          expiresAt: expiresAt,
        );
      }
    }
    throw const ParsingException('unexpected pairing code response');
  }

  final String id;
  final String code;
  final String shortCode;
  final DateTime expiresAt;

  PairingCode toEntity() => PairingCode(
    id: id,
    code: code,
    shortCode: shortCode,
    expiresAt: expiresAt,
  );
}

final class PairingCodeStatusModel {
  const PairingCodeStatusModel({required this.consumed, this.profileId});

  factory PairingCodeStatusModel.fromJson(Object? json) {
    if (json is Map && json['consumed'] is bool) {
      final profileId = json['parent_profile_id'];
      return PairingCodeStatusModel(
        consumed: json['consumed'] as bool,
        profileId: profileId is String ? profileId : null,
      );
    }
    throw const ParsingException('unexpected pairing code status response');
  }

  final bool consumed;
  final String? profileId;

  PairingCodeStatus toEntity() =>
      PairingCodeStatus(consumed: consumed, profileId: profileId);
}

final class ParentProfileSummaryModel {
  const ParentProfileSummaryModel({
    required this.id,
    required this.displayName,
    this.today,
  });

  factory ParentProfileSummaryModel.fromJson(Object? json) {
    if (json is Map) {
      final id = json['id'];
      final name = json['display_name'];
      if (id is String && id.isNotEmpty && name is String) {
        return ParentProfileSummaryModel(
          id: id,
          displayName: name,
          today: TodaySummaryModel.tryParse(json['today']),
        );
      }
    }
    throw const ParsingException('unexpected parent profile');
  }

  final String id;
  final String displayName;
  final TodaySummary? today;

  ParentProfileSummary toEntity() =>
      ParentProfileSummary(id: id, displayName: displayName, today: today);
}
