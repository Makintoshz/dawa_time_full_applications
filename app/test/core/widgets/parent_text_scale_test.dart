import 'package:app/src/core/widgets/parent_text_scale.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<double> effectiveScale(
    WidgetTester tester,
    double system, {
    required bool isParent,
  }) async {
    late double scale;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(system)),
        child: ParentTextScale(
          isParent: isParent,
          child: Builder(
            builder: (context) {
              scale = MediaQuery.textScalerOf(context).scale(10) / 10;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    return scale;
  }

  testWidgets('parent mode clamps the system scale to 1.0–1.3', (tester) async {
    expect(
      await effectiveScale(tester, 2.0, isParent: true),
      closeTo(1.3, 1e-9),
    );
    expect(
      await effectiveScale(tester, 0.8, isParent: true),
      closeTo(1.0, 1e-9),
    );
    expect(
      await effectiveScale(tester, 1.2, isParent: true),
      closeTo(1.2, 1e-9),
    );
  });

  testWidgets('follower mode keeps the system scale', (tester) async {
    expect(
      await effectiveScale(tester, 2.0, isParent: false),
      closeTo(2.0, 1e-9),
    );
    expect(
      await effectiveScale(tester, 0.8, isParent: false),
      closeTo(0.8, 1e-9),
    );
  });
}
