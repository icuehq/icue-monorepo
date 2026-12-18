import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:facility_management/src/models/facility_task.dart';
import 'package:facility_management/src/models/facility_task_status.dart';
import 'package:facility_management/src/providers/facility_provider.dart';
import 'package:facility_management/src/ui/facility_routes.dart';
import 'package:facility_management/src/ui/widgets/glass_circle_button.dart';
import 'package:facility_management/src/ui/widgets/qr_corner_painter.dart';
import 'package:facility_management/src/ui/widgets/scanner_action_button.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

part 'package:facility_management/src/ui/widgets/scanner/basic_processing_overlay.dart';
part 'package:facility_management/src/ui/widgets/scanner/basic_workflow.dart';
part 'package:facility_management/src/ui/widgets/scanner/manual_entry_sheet.dart';

class FacilityQrScannerPage extends StatefulWidget {
  const FacilityQrScannerPage({
    super.key,
    this.onScanned,
    this.isBasic = false,
  });

  final void Function(String qrCode)? onScanned;
  final bool isBasic;

  @override
  State<FacilityQrScannerPage> createState() => _FacilityQrScannerPageState();
}

class _FacilityQrScannerPageState extends State<FacilityQrScannerPage>
    with SingleTickerProviderStateMixin {
  /// `setState` for the sections kept in part files.
  void _update(VoidCallback change) => setState(change);

  late final MobileScannerController _scannerController;
  late final AnimationController _animationController;
  late final Animation<double> _scanAnimation;

  bool _isProcessing = false;
  bool _isTorchOn = false;
  CameraFacing _facing = CameraFacing.back;

  // Basic facility processing state
  String? _scannedCode;
  int _basicStep = 1; // 1: checking schedule, 2: starting task, 3: task ready
  String? _basicErrorMessage;
  FacilityTask? _targetTask;

  @override
  void initState() {
    super.initState();
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
    );

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _scanAnimation = Tween<double>(begin: 0.05, end: 0.95).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  void _handleBarcode(BarcodeCapture capture) {
    if (_isProcessing) return;

    final barcode = capture.barcodes.firstOrNull;
    final code = barcode?.rawValue?.trim();

    if (code != null && code.isNotEmpty) {
      if (widget.onScanned != null) {
        setState(() => _isProcessing = true);
        HapticFeedback.mediumImpact();
        widget.onScanned!(code);
        if (mounted) Navigator.of(context).pop(code);
      } else if (widget.isBasic) {
        _processBasicWorkflow(code);
      } else {
        setState(() => _isProcessing = true);
        HapticFeedback.mediumImpact();
        final targetRoute = Uri(
          path: FacilityRoutes.qrTasks,
          queryParameters: {'qrCode': code},
        ).toString();
        context.pushReplacement(targetRoute);
      }
    }
  }

  Future<void> _resetScanner() async {
    setState(() {
      _isProcessing = false;
      _scannedCode = null;
      _basicErrorMessage = null;
      _basicStep = 1;
      _targetTask = null;
    });
    try {
      await _scannerController.start();
    } catch (_) {
      // errors:ok best effort: not every camera supports this
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _scannerController.toggleTorch();
      setState(() => _isTorchOn = !_isTorchOn);
    } catch (_) {
      // errors:ok best effort: not every camera supports this
    }
  }

  Future<void> _switchCamera() async {
    try {
      await _scannerController.switchCamera();
      setState(() {
        _facing = _facing == CameraFacing.back
            ? CameraFacing.front
            : CameraFacing.back;
      });
    } catch (_) {
      // errors:ok best effort: not every camera supports this
    }
  }

  void _submitManual(
    BuildContext ctx,
    TextEditingController controller,
    GlobalKey<FormState> formKey,
  ) {
    if (!formKey.currentState!.validate()) return;
    final code = controller.text.trim();
    Navigator.pop(ctx);

    if (widget.onScanned != null) {
      widget.onScanned!(code);
      if (mounted) Navigator.of(context).pop(code);
    } else if (widget.isBasic) {
      _processBasicWorkflow(code);
    } else {
      final targetRoute = Uri(
        path: FacilityRoutes.qrTasks,
        queryParameters: {'qrCode': code},
      ).toString();
      context.pushReplacement(targetRoute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.of(context).size;
    final scanAreaSize = (size.width * 0.72).clamp(240.0, 320.0);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Camera Live Scanner View
          MobileScanner(
            controller: _scannerController,
            onDetect: _handleBarcode,
            errorBuilder: (context, error) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.videocam_off_outlined,
                        color: Colors.white70,
                        size: 64,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Camera error: ${error.errorCode.name}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Please ensure camera permissions are granted or use manual entry below.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        icon: const Icon(Icons.keyboard),
                        label: const Text('Enter Code Manually'),
                        onPressed: _showManualEntrySheet,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          // 2. Viewfinder Overlay with Dark Scrim
          ColorFiltered(
            colorFilter: ColorFilter.mode(
              Colors.black.withValues(alpha: 0.65),
              BlendMode.srcOut,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    backgroundBlendMode: BlendMode.dstOut,
                  ),
                ),
                Center(
                  child: Container(
                    width: scanAreaSize,
                    height: scanAreaSize,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 3. Viewfinder Corner Markers & Animated Laser
          Center(
            child: SizedBox(
              width: scanAreaSize,
              height: scanAreaSize,
              child: Stack(
                children: [
                  // Corner markers
                  CustomPaint(
                    size: Size(scanAreaSize, scanAreaSize),
                    painter: QrCornerPainter(
                      color: theme.colorScheme.primary,
                      cornerLength: 28,
                      strokeWidth: 4,
                      borderRadius: 20,
                    ),
                  ),

                  // Animated Scanning Laser Bar
                  AnimatedBuilder(
                    animation: _scanAnimation,
                    builder: (context, child) {
                      return Positioned(
                        top: scanAreaSize * _scanAnimation.value,
                        left: 12,
                        right: 12,
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                theme.colorScheme.primary.withValues(
                                  alpha: 0.0,
                                ),
                                theme.colorScheme.primary,
                                Colors.white,
                                theme.colorScheme.primary,
                                theme.colorScheme.primary.withValues(
                                  alpha: 0.0,
                                ),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.8,
                                ),
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          // 4. Top App Bar with Controls
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Back button
                  GlassCircleButton(
                    icon: Icons.arrow_back,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Text(
                    widget.isBasic ? 'Scan Location QR' : 'Scan Facility QR',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                    ),
                  ),
                  // Torch toggle
                  GlassCircleButton(
                    icon: _isTorchOn ? Icons.flash_on : Icons.flash_off,
                    color: _isTorchOn ? Colors.amber : Colors.white,
                    onPressed: _toggleTorch,
                  ),
                ],
              ),
            ),
          ),

          // 5. Bottom Controls & Instructions
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 30),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.qr_code_scanner,
                            color: Colors.white70,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Align the facility QR code within frame',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Switch Camera
                        ScannerActionButton(
                          icon: Icons.cameraswitch_outlined,
                          label: 'Flip',
                          onTap: _switchCamera,
                        ),
                        // Manual Entry
                        ScannerActionButton(
                          icon: Icons.keyboard_alt_outlined,
                          label: 'Enter Code',
                          isPrimary: true,
                          onTap: _showManualEntrySheet,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 6. Processing / Success Indicator or Basic Facility Workflow Overlay
          if (_isProcessing)
            widget.isBasic
                ? _buildBasicProcessingOverlay()
                : Container(
                    color: Colors.black54,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'QR Code Detected!',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Loading cleaning tasks...',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
        ],
      ),
    );
  }
}
