import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/result/result.dart';
import '../../../../core/widgets/pill_placeholder.dart';
import '../../../../localization/localization.dart';
import '../../domain/entities/medicine.dart';
import '../../domain/usecases/get_medicine_photo.dart';

typedef MedicinePhotoLoader = Future<Result<Uint8List>> Function(
  String medicineId,
  String photoId,
);

class MedicinePhotoView extends StatefulWidget {
  const MedicinePhotoView({
    super.key,
    required this.medicine,
    this.size = AppSpacing.s7,
    this.loader,
  });

  final Medicine medicine;
  final double size;

  final MedicinePhotoLoader? loader;

  @override
  State<MedicinePhotoView> createState() => _MedicinePhotoViewState();
}

class _MedicinePhotoViewState extends State<MedicinePhotoView> {
  Future<Result<Uint8List>>? _photo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MedicinePhotoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.medicine.id != widget.medicine.id ||
        oldWidget.medicine.photoId != widget.medicine.photoId) {
      _load();
    }
  }

  void _load() {
    final photoId = widget.medicine.photoId;
    final loader = widget.loader ?? _defaultLoader;
    _photo = photoId == null ? null : loader(widget.medicine.id, photoId);
  }

  static Future<Result<Uint8List>> _defaultLoader(
    String medicineId,
    String photoId,
  ) => sl<GetMedicinePhoto>()((medicineId: medicineId, photoId: photoId));

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    if (photo == null) return PillPlaceholder(size: widget.size);
    return FutureBuilder<Result<Uint8List>>(
      future: photo,
      builder: (context, snapshot) => switch (snapshot.data) {
        Ok(:final value) => MedicinePhotoImage(bytes: value, size: widget.size),
        _ => PillPlaceholder(size: widget.size),
      },
    );
  }
}

class MedicinePhotoImage extends StatelessWidget {
  const MedicinePhotoImage({
    super.key,
    required this.bytes,
    this.size = AppSpacing.s7,
  });

  final Uint8List bytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.medicinePhotoLabel,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Image.memory(
          bytes,
          key: const Key('medicine_photo_image'),
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => PillPlaceholder(size: size),
        ),
      ),
    );
  }
}
