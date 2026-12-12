import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/colors.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/result/result.dart';
import '../../../../core/widgets/pill_placeholder.dart';
import '../../../medicines/domain/usecases/get_current_medicine_photo.dart';
import '../../../medicines/presentation/widgets/medicine_photo_view.dart';

typedef BoardPhotoLoader = Future<Result<Uint8List>> Function(
  String medicineId,
);

class BoardThumb extends StatefulWidget {
  const BoardThumb({
    super.key,
    required this.medicineId,
    required this.hasPhoto,
    this.loader,
  });

  final String medicineId;
  final bool hasPhoto;

  final BoardPhotoLoader? loader;

  @override
  State<BoardThumb> createState() => _BoardThumbState();
}

class _BoardThumbState extends State<BoardThumb> {
  Future<Result<Uint8List>>? _photo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(BoardThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.medicineId != widget.medicineId ||
        oldWidget.hasPhoto != widget.hasPhoto) {
      _load();
    }
  }

  void _load() {
    final loader = widget.loader ?? _defaultLoader;
    _photo = widget.hasPhoto ? loader(widget.medicineId) : null;
  }

  static Future<Result<Uint8List>> _defaultLoader(String medicineId) =>
      sl<GetCurrentMedicinePhoto>()(medicineId);

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    if (photo == null) return const PillPlaceholder(size: AppSpacing.s7);
    return FutureBuilder<Result<Uint8List>>(
      future: photo,
      builder: (context, snapshot) => switch (snapshot.data) {
        Ok(:final value) => MedicinePhotoImage(
          bytes: value,
          size: AppSpacing.s7,
        ),
        _ => const PillPlaceholder(size: AppSpacing.s7),
      },
    );
  }
}
