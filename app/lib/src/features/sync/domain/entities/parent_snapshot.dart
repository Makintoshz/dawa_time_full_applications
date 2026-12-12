import 'package:equatable/equatable.dart';

import '../../../medicines/domain/entities/medicine.dart';

final class ParentSnapshot extends Equatable {
  const ParentSnapshot({
    required this.profileId,
    required this.displayName,
    required this.timezone,
    required this.version,
    required this.medicines,
    this.photoPaths = const {},
  });

  final String profileId;
  final String displayName;
  final String timezone;
  final int version;
  final List<Medicine> medicines;

  final Map<String, String> photoPaths;

  ParentSnapshot withPhotoPaths(Map<String, String> paths) => ParentSnapshot(
    profileId: profileId,
    displayName: displayName,
    timezone: timezone,
    version: version,
    medicines: medicines,
    photoPaths: paths,
  );

  @override
  List<Object?> get props => [
    profileId,
    displayName,
    timezone,
    version,
    medicines,
    photoPaths,
  ];
}
