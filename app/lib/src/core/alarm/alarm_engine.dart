import 'package:equatable/equatable.dart';

final class RingRequest extends Equatable {
  const RingRequest({
    required this.ringId,
    required this.fireAt,
    required this.title,
    required this.body,
  });

  final int ringId;
  final DateTime fireAt;
  final String title;
  final String body;

  @override
  List<Object?> get props => [ringId, fireAt, title, body];
}

abstract interface class AlarmEngine {
  int? get capacity;

  Future<void> initialize();

  Future<String> schedule(RingRequest request);

  Future<void> cancel(String platformId);

  Future<void> cancelAll();

  Future<void> stopSound(String platformId);

  Stream<String> get fired;

  Future<String?> active();
}
