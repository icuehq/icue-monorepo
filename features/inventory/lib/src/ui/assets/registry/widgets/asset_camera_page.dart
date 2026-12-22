import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Reads one asset label (Code 128) with the device camera and pops its value.
class AssetCameraPage extends StatefulWidget {
  const AssetCameraPage({super.key});

  static Future<String?> show(BuildContext context) => Navigator.of(context)
      .push<String>(MaterialPageRoute(builder: (_) => const AssetCameraPage()));

  @override
  State<AssetCameraPage> createState() => _AssetCameraPageState();
}

class _AssetCameraPageState extends State<AssetCameraPage> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.code128],
  );
  bool _found = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _detected(BarcodeCapture capture) {
    final code = capture.barcodes.firstOrNull?.rawValue;
    // The camera keeps reporting the same label; pop only once.
    if (_found || code == null || code.isEmpty) return;
    _found = true;
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan barcode label')),
    body: MobileScanner(
      controller: _controller,
      onDetect: _detected,
      errorBuilder: (context, error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            error.errorCode == MobileScannerErrorCode.permissionDenied
                ? 'Camera access is off. Allow it in your device or browser settings, then try again.'
                : 'The camera could not start. Use a scanner or type the asset ID instead.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
