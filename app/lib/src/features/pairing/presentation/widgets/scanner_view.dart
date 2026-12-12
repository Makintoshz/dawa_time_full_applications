import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

typedef ScannerViewBuilder = Widget Function(
  BuildContext context,
  ValueChanged<String> onCode,
  VoidCallback onCameraDenied,
);

Widget mobileScannerView(
  BuildContext context,
  ValueChanged<String> onCode,
  VoidCallback onCameraDenied,
) {
  return MobileScanner(
    onDetect: (capture) {
      for (final barcode in capture.barcodes) {
        final raw = barcode.rawValue;
        if (raw != null && raw.isNotEmpty) {
          onCode(raw);
          return;
        }
      }
    },
    errorBuilder: (context, error) =>
        _ScannerError(error: error, onCameraDenied: onCameraDenied),
  );
}

class _ScannerError extends StatefulWidget {
  const _ScannerError({required this.error, required this.onCameraDenied});

  final MobileScannerException error;
  final VoidCallback onCameraDenied;

  @override
  State<_ScannerError> createState() => _ScannerErrorState();
}

class _ScannerErrorState extends State<_ScannerError> {
  @override
  void initState() {
    super.initState();
    if (widget.error.errorCode == MobileScannerErrorCode.permissionDenied) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCameraDenied();
      });
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
