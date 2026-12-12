import 'package:material_ui/material_ui.dart';

class ParentTextScale extends StatelessWidget {
  const ParentTextScale({
    super.key,
    required this.isParent,
    required this.child,
  });

  static const double minScale = 1.0;
  static const double maxScale = 1.3;

  final bool isParent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isParent) return child;
    return MediaQuery.withClampedTextScaling(
      minScaleFactor: minScale,
      maxScaleFactor: maxScale,
      child: child,
    );
  }
}
