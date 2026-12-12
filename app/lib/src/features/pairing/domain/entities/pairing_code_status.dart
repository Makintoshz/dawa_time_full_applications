import 'package:equatable/equatable.dart';

final class PairingCodeStatus extends Equatable {
  const PairingCodeStatus({required this.consumed, this.profileId});

  final bool consumed;
  final String? profileId;

  @override
  List<Object?> get props => [consumed, profileId];
}
