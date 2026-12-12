import 'package:equatable/equatable.dart';

final class ProfileDeletedSignal extends Equatable {
  const ProfileDeletedSignal(this.profileId);

  final String profileId;

  static ProfileDeletedSignal? tryParse(Map<String, dynamic> data) {
    if (data['type'] != 'profile_deleted') return null;
    final profileId = data['profile_id'];
    if (profileId is! String || profileId.isEmpty) return null;
    return ProfileDeletedSignal(profileId);
  }

  @override
  List<Object?> get props => [profileId];
}
