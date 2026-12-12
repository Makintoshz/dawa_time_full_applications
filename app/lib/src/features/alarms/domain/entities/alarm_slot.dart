import 'package:equatable/equatable.dart';

import '../../../medicines/domain/entities/medicine.dart';
import 'dose_slot.dart';

final class AlarmSlot extends Equatable {
  const AlarmSlot({
    required this.slot,
    required this.ring,
    required this.platformId,
    this.photoPaths = const {},
  });

  const AlarmSlot.late({
    required DoseSlot slot,
    Map<String, String> photoPaths = const {},
  }) : this(slot: slot, ring: 0, platformId: '', photoPaths: photoPaths);

  final DoseSlot slot;
  final int ring;
  final String platformId;
  final Map<String, String> photoPaths;

  List<Medicine> get medicines => slot.medicines;

  bool get isSilent => ring == 0 && platformId.isEmpty;

  String? photoPathOf(Medicine medicine) {
    final photoId = medicine.photoId;
    return photoId == null ? null : photoPaths[photoId];
  }

  @override
  List<Object?> get props => [slot, ring, platformId, photoPaths];
}
