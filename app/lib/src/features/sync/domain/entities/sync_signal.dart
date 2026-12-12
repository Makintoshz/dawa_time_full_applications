import 'package:equatable/equatable.dart';

final class SyncSignal extends Equatable {
  const SyncSignal({required this.version, this.profileId});

  final int version;
  final String? profileId;

  static SyncSignal? tryParse(Map<String, dynamic> data) {
    if (data['type'] != 'sync') return null;
    final version = int.tryParse('${data['v']}');
    if (version == null) return null;
    final profileId = data['profile_id'];
    return SyncSignal(
      version: version,
      profileId: profileId is String ? profileId : null,
    );
  }

  @override
  List<Object?> get props => [version, profileId];
}
