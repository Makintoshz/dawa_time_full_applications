import 'dart:typed_data';

import 'package:app/src/core/error/failures.dart';
import 'package:app/src/core/result/result.dart';
import 'package:app/src/core/widgets/pill_placeholder.dart';
import 'package:app/src/features/medicines/presentation/widgets/medicine_card.dart';
import 'package:app/src/features/medicines/presentation/widgets/medicine_photo_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/mocks.dart';
import '../../../../helpers/pump_app.dart';

void main() {
  final png = Uint8List.fromList(img.encodePng(img.Image(width: 4, height: 4)));

  testWidgets('a medicine with a photo shows it, rounded lg', (tester) async {
    final loads = <(String, String)>[];
    await tester.pumpWidget(
      wrapWithApp(
        Scaffold(
          body: MedicineCard(
            medicine: tMedicineWithPhoto,
            photoLoader: (medicineId, photoId) async {
              loads.add((medicineId, photoId));
              return Ok(png);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(loads, [(tMedicineWithPhoto.id, tPhotoId)]);
    expect(find.byKey(const Key('medicine_photo_image')), findsOneWidget);
    expect(find.byType(PillPlaceholder), findsNothing);
    final clip = tester.widget<ClipRRect>(
      find.ancestor(
        of: find.byKey(const Key('medicine_photo_image')),
        matching: find.byType(ClipRRect),
      ),
    );
    expect(clip.borderRadius, BorderRadius.circular(22));
    expect(find.bySemanticsLabel(RegExp('صورة الدواء')), findsOneWidget);
  });

  testWidgets('without a photo: the pill placeholder and no fetch', (
    tester,
  ) async {
    var loads = 0;
    await tester.pumpWidget(
      wrapWithApp(
        Scaffold(
          body: MedicineCard(
            medicine: tMedicine,
            photoLoader: (_, _) async {
              loads++;
              return Ok(png);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(loads, 0);
    expect(find.byType(PillPlaceholder), findsOneWidget);
    expect(find.byKey(const Key('medicine_photo_image')), findsNothing);
  });

  testWidgets('a failed fetch shows the placeholder', (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        Scaffold(
          body: MedicineCard(
            medicine: tMedicineWithPhoto,
            photoLoader: (_, _) async => const Err(NotFoundFailure()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PillPlaceholder), findsOneWidget);
    expect(find.byKey(const Key('medicine_photo_image')), findsNothing);
  });

  testWidgets('a rebuild with the same photo id does not load again', (
    tester,
  ) async {
    final loads = <String>[];
    Future<Result<Uint8List>> loader(String _, String photoId) async {
      loads.add(photoId);
      return Ok(png);
    }

    await tester.pumpWidget(
      wrapWithApp(
        MedicinePhotoView(medicine: tMedicineWithPhoto, loader: loader),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      wrapWithApp(
        MedicinePhotoView(medicine: tMedicineWithPhoto, loader: loader),
      ),
    );
    await tester.pumpAndSettle();
    expect(loads, [tPhotoId]);
  });
}
