import 'package:equatable/equatable.dart';

final class ScheduledRing extends Equatable {
  const ScheduledRing({
    required this.ringId,
    required this.platformId,
    required this.profileId,
    required this.scheduledAt,
    required this.ring,
    required this.fireAt,
    required this.body,
  });

  final int ringId;
  final String platformId;
  final String profileId;
  final DateTime scheduledAt;
  final int ring;
  final DateTime fireAt;
  final String body;

  @override
  List<Object?> get props => [
    ringId,
    platformId,
    profileId,
    scheduledAt,
    ring,
    fireAt,
    body,
  ];
}
