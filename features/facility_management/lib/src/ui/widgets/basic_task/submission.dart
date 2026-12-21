part of 'package:facility_management/src/ui/basic_facility_task_detail_page.dart';

extension _Submission on _BasicFacilityTaskDetailPageState {
  Future<void> _submitCleaning() async {
    final taskId = _activeFacilityTask?.id;
    if (taskId == null) {
      IcueToast.error(context, 'No valid task selected.');
      return;
    }

    if (_selectedPhotos.isEmpty) {
      IcueToast.error(
        context,
        'Please take at least 1 photo of the cleaned area before submitting.',
      );
      return;
    }

    _update(() => _isSubmitting = true);
    final prov = context.read<FacilityProvider>();

    try {
      showBusyDialog(context, 'Submitting cleaning photos...');

      final currentStatus =
          _activeFacilityTask?.taskStatus ?? FacilityTaskStatus.pending;

      if (currentStatus == FacilityTaskStatus.pending) {
        await reportTaskResult(context, prov, prov.startCleaningTask(taskId));
      }

      final docIds = await prov.uploadCleaningTaskPhotos(_selectedPhotos);

      if (docIds.isEmpty && _selectedPhotos.isNotEmpty) {
        if (mounted) {
          hideBusyDialog(context);
          IcueToast.error(context, 'Photo upload failed. Please try again.');
        }
        return;
      }

      final checklistResults = <Map<String, dynamic>>[];

      final remarks = _remarksController.text.trim().isNotEmpty
          ? _remarksController.text.trim()
          : 'Cleaning completed';

      if (!mounted) return;
      final success = await reportTaskResult(
        context,
        prov,
        prov.completeCleaningTask(
          taskId,
          remarks,
          checklistResults,
          [],
          docIds,
        ),
      );

      if (mounted) {
        hideBusyDialog(context);
        if (success) {
          _update(() {
            _activeFacilityTask = _activeFacilityTask?.copyWith(
              status: 'COMPLETED',
            );
          });
          unawaited(HapticFeedback.heavyImpact());
        }
      }
    } catch (error, stack) {
      reportError(
        error,
        stack,
        'facility_management.basic_facility_task_detail_page',
      );
      if (mounted) {
        hideBusyDialog(context);
        IcueToast.error(context, 'Error submitting task.');
      }
    } finally {
      if (mounted) {
        _update(() => _isSubmitting = false);
      }
    }
  }
}
