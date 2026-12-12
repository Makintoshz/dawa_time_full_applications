import 'package:equatable/equatable.dart';

final class DoseMissedSignal extends Equatable {
  const DoseMissedSignal({required this.profileId, this.eventId});

  final String profileId;
  final String? eventId;

  static DoseMissedSignal? tryParse(Map<String, dynamic> data) {
    if (data['type'] != 'dose_missed') return null;
    final profileId = data['profile_id'];
    if (profileId is! String || profileId.isEmpty) return null;
    final eventId = data['event_id'];
    return DoseMissedSignal(
      profileId: profileId,
      eventId: eventId is String && eventId.isNotEmpty ? eventId : null,
    );
  }

  int get notificationId => (eventId ?? profileId).hashCode & 0x7fffffff;

  @override
  List<Object?> get props => [profileId, eventId];
}
