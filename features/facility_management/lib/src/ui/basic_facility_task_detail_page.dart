import 'dart:async';
import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:camera/camera.dart';
import 'package:facility_management/src/models/facility_task.dart';
import 'package:facility_management/src/models/facility_task_status.dart';
import 'package:facility_management/src/providers/facility_provider.dart';
import 'package:facility_management/src/ui/facility_routes.dart';
import 'package:facility_management/src/ui/widgets/facility_feedback.dart';
import 'package:facility_management/src/ui/widgets/glass_circle_button.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

part 'package:facility_management/src/ui/widgets/basic_task/submission.dart';
part 'package:facility_management/src/ui/widgets/basic_task/camera_section.dart';
part 'package:facility_management/src/ui/widgets/basic_task/completed_view.dart';
part 'package:facility_management/src/ui/widgets/basic_task/data_panel.dart';

/// Screen designed specifically for facility cleaners in Basic Facility Management mode.
/// UX Optimization:
/// - 70-75% screen: Live camera viewfinder for instant on-site photo capture (no gallery).
/// - Interactive photo slots above shutter: "fill the boxes" visual cue.
/// - Bottom panel: Clean task details + large "Submit Cleaning" button (zero wasted space).
class BasicFacilityTaskDetailPage extends StatefulWidget {
  const BasicFacilityTaskDetailPage({super.key, this.qrCode, this.taskId});

  final String? qrCode;
  final int? taskId;

  @override
  State<BasicFacilityTaskDetailPage> createState() =>
      _BasicFacilityTaskDetailPageState();
}

class _BasicFacilityTaskDetailPageState
    extends State<BasicFacilityTaskDetailPage>
    with WidgetsBindingObserver {
  /// `setState` for the sections kept in part files.
  void _update(VoidCallback change) => setState(change);

  FacilityTask? _activeFacilityTask;
  List<FacilityTask> _availableTasks = [];
  CameraController? _cameraController;
  String? _errorMessage;
  String? _facilityName;
  String? _facilityPath;
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isTakingPhoto = false;
  bool _isTorchOn = false;
  final TextEditingController _remarksController = TextEditingController();
  final Map<String, String> _remotePhotoUrls = {};
  final List<XFile> _selectedPhotos = [];
  bool _showShutterFlash = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      controller.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTaskData();
      _initCamera();
    });
  }

  String get _displayFacilityPath {
    final raw = _facilityPath;
    if (raw == null || raw.trim().isEmpty) return '';
    return raw
        .split('||')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(' • ');
  }

  int get _maxPhotos =>
      context.read<AuthProvider>().appSettings?.facility?.maxCleaningImages ??
      3;

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        backCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      // Explicitly turn off flash to disable pre-capture AE metering delay
      try {
        await controller.setFlashMode(FlashMode.off);
      } catch (_) {
        // errors:ok best effort: not every camera supports this
      }

      setState(() {
        _cameraController = controller;
      });
    } catch (error, stack) {
      reportError(
        error,
        stack,
        'facility_management.basic_facility_task_detail_page',
      );
    }
  }

  Future<void> _loadTaskData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final prov = context.read<FacilityProvider>();

    try {
      final shouldFetch =
          prov.cleaningTasksQr.isEmpty ||
          (widget.qrCode != null &&
              widget.qrCode!.isNotEmpty &&
              prov.currentFacilityQr?.qrCode.toLowerCase() !=
                  widget.qrCode!.trim().toLowerCase());

      if (shouldFetch && widget.qrCode != null && widget.qrCode!.isNotEmpty) {
        await prov.getCleaningTasksByQR(
          DateTime.now(),
          widget.qrCode!.trim(),
          isBasicFacilityMgmt: true,
        );
      }

      final tasks = prov.cleaningTasksQr.isNotEmpty
          ? prov.cleaningTasksQr
          : prov.cleaningTasks;
      _availableTasks = tasks;

      if (tasks.isNotEmpty) {
        FacilityTask? taskToSelect;
        if (widget.taskId != null) {
          taskToSelect = tasks.cast<FacilityTask?>().firstWhere(
            (t) => t?.id == widget.taskId,
            orElse: () => null,
          );
        }

        taskToSelect ??= tasks.cast<FacilityTask?>().firstWhere(
          (t) => t?.taskStatus == FacilityTaskStatus.inProgress,
          orElse: () => tasks.cast<FacilityTask?>().firstWhere(
            (t) => t?.taskStatus == FacilityTaskStatus.pending,
            orElse: () => tasks.first,
          ),
        );

        if (taskToSelect != null) {
          _activeFacilityTask = taskToSelect;
          _facilityName =
              taskToSelect.scheduleName ??
              prov.currentFacilityQr?.name ??
              'Cleaning Area';
          _facilityPath =
              prov.currentFacilityQr?.facilityPath ?? taskToSelect.facilityPath;

          // Auto-start task if it is still pending
          if (taskToSelect.taskStatus == FacilityTaskStatus.pending &&
              taskToSelect.id != null) {
            await prov.startCleaningTask(taskToSelect.id!);
            _activeFacilityTask = taskToSelect.copyWith(status: 'IN_PROGRESS');
          }
        }
      } else {
        _errorMessage =
            prov.errorMessage ??
            'No cleaning tasks scheduled for this location today.';
      }
    } catch (error, stack) {
      reportError(
        error,
        stack,
        'facility_management.basic_facility_task_detail_page',
      );
      _errorMessage = 'Failed to load task details. Please check connection.';
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _selectTask(FacilityTask task) {
    if (task.id == null || task.id == _activeFacilityTask?.id) return;
    final prov = context.read<FacilityProvider>();
    setState(() {
      _activeFacilityTask = task;
      _facilityName =
          task.scheduleName ?? prov.currentFacilityQr?.name ?? 'Cleaning Area';
      _facilityPath = prov.currentFacilityQr?.facilityPath ?? task.facilityPath;
      _selectedPhotos.clear();
      _remotePhotoUrls.clear();
    });
  }

  Future<void> _capturePhoto() async {
    if (_selectedPhotos.length >= _maxPhotos) {
      IcueToast.error(context, 'Maximum $_maxPhotos photos already added.');
      return;
    }

    if (_cameraController != null && _cameraController!.value.isInitialized) {
      if (_isTakingPhoto) return;
      setState(() {
        _isTakingPhoto = true;
        _showShutterFlash = true;
      });

      // Instant physical feedback right when button is tapped
      unawaited(HapticFeedback.lightImpact());

      // Reset shutter flash animation after 70ms
      Future<void>.delayed(const Duration(milliseconds: 70), () {
        if (mounted) setState(() => _showShutterFlash = false);
      });

      try {
        final photo = await _cameraController!.takePicture();
        if (mounted) {
          setState(() {
            _selectedPhotos.add(photo);
          });
          unawaited(HapticFeedback.mediumImpact());
        }
      } catch (error, stack) {
        reportError(
          error,
          stack,
          'facility_management.basic_facility_task_detail_page',
        );
        if (mounted) {
          IcueToast.error(context, 'Failed to capture photo.');
        }
      } finally {
        if (mounted) setState(() => _isTakingPhoto = false);
      }
    } else {
      // Fallback for tests, emulators, or cameras initializing
      try {
        final photo = await ImagePicker().pickImage(
          source: ImageSource.camera,
          imageQuality: 30,
        );
        if (photo != null && mounted) {
          setState(() {
            _selectedPhotos.add(photo);
          });
          unawaited(HapticFeedback.mediumImpact());
        }
      } catch (error, stack) {
        reportError(
          error,
          stack,
          'facility_management.basic_facility_task_detail_page',
        );
        if (!mounted) return;
        IcueToast.error(context, 'Could not capture photo.');
      }
    }
  }

  Future<void> _toggleTorch() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }
    try {
      final nextMode = _isTorchOn ? FlashMode.off : FlashMode.torch;
      await _cameraController!.setFlashMode(nextMode);
      setState(() => _isTorchOn = !_isTorchOn);
    } catch (_) {
      // errors:ok best effort: not every camera supports this
    }
  }

  void _removePhoto(int index) {
    if (index >= 0 && index < _selectedPhotos.length) {
      setState(() {
        _selectedPhotos.removeAt(index);
      });
      HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 16),
              Text(
                'Finding cleaning task...',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Clean Location'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.go('/'),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.info_outline,
                    color: Colors.red.shade600,
                    size: 48,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _loadTaskData,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: () =>
                          context.pushReplacement(FacilityRoutes.basicScanner),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('Scan QR'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final isCompleted =
        _activeFacilityTask?.taskStatus == FacilityTaskStatus.completed;

    if (isCompleted) {
      return _buildCompletedScreen();
    }

    // Main Camera Viewport + Natural Bottom Panel
    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(
        children: [
          // 1. TOP LIVE CAMERA VIEWPORT (Fills available space)
          Expanded(child: _buildCameraViewport()),

          // 2. BOTTOM COMPACT TASK INFO & SUBMIT BAR (Natural height, no empty gaps)
          _buildBottomDataPanel(),
        ],
      ),
    );
  }
}
