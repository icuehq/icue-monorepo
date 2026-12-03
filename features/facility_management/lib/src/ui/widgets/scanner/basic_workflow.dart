part of 'package:facility_management/src/ui/facility_qr_scanner_page.dart';

extension _BasicWorkflow on _FacilityQrScannerPageState {
  Future<void> _processBasicWorkflow(String code) async {
    _update(() {
      _isProcessing = true;
      _scannedCode = code;
      _basicStep = 1;
      _basicErrorMessage = null;
      _targetTask = null;
    });

    unawaited(HapticFeedback.mediumImpact());

    try {
      await _scannerController.stop();
    } catch (_) {
      // errors:ok best effort: not every camera supports this
    }
    if (!mounted) return;

    final prov = context.read<FacilityProvider>();

    try {
      // Step 1: Call getFacilityTasksByQrCode with IsBasicFacilityMgmt: true
      final fetchSuccess = await prov.getCleaningTasksByQR(
        DateTime.now(),
        code,
        isBasicFacilityMgmt: true,
      );

      if (!mounted) return;

      if (!fetchSuccess) {
        _update(() {
          _basicErrorMessage =
              prov.errorMessage ??
              'Could not find cleaning tasks for this QR code.';
        });
        return;
      }

      final tasks = prov.cleaningTasksQr;
      if (tasks.isEmpty) {
        _update(() {
          _basicErrorMessage =
              'No cleaning tasks scheduled for this location today.';
        });
        return;
      }

      // Select active task: inProgress > pending > first
      final task = tasks.firstWhere(
        (t) => t.taskStatus == FacilityTaskStatus.inProgress,
        orElse: () => tasks.firstWhere(
          (t) => t.taskStatus == FacilityTaskStatus.pending,
          orElse: () => tasks.first,
        ),
      );
      _targetTask = task;

      // If task is completed, navigate to details to view completion state
      if (task.taskStatus == FacilityTaskStatus.completed) {
        _update(() => _basicStep = 3);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        if (mounted) {
          final targetRoute = Uri(
            path: FacilityRoutes.basicTaskDetail,
            queryParameters: {
              if (task.id != null) 'taskId': task.id.toString(),
              'qrCode': code,
            },
          ).toString();
          context.pushReplacement(targetRoute);
        }
        return;
      }

      // Step 2: Immediately call startCleaningTask
      _update(() => _basicStep = 2);

      if (task.taskStatus == FacilityTaskStatus.pending && task.id != null) {
        final startSuccess = await prov.startCleaningTask(task.id!);
        if (!mounted) return;

        if (!startSuccess) {
          _update(() {
            _basicErrorMessage =
                prov.errorMessage ??
                'Failed to start cleaning task. Please try again.';
          });
          return;
        }
      }

      // Step 3: Success! Both API calls succeeded
      _update(() => _basicStep = 3);
      unawaited(HapticFeedback.heavyImpact());

      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (mounted) {
        final targetRoute = Uri(
          path: FacilityRoutes.basicTaskDetail,
          queryParameters: {
            if (task.id != null) 'taskId': task.id.toString(),
            'qrCode': code,
          },
        ).toString();
        context.pushReplacement(targetRoute);
      }
    } catch (error, stack) {
      reportError(error, stack, 'facility_management.basic_workflow');
      if (mounted) {
        _update(() {
          _basicErrorMessage =
              'An error occurred while setting up the cleaning task.';
        });
      }
    }
  }
}
