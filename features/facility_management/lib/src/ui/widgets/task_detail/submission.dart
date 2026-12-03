part of 'package:facility_management/src/ui/facility_task_detail_page.dart';

extension _Submission on _FacilityTaskDetailPageState {
  Future<void> _handleCompleteTask(CleaningTask task) async {
    final prov = context.read<FacilityProvider>();

    final completedCount = _checklist.where((c) => c.completed).length;
    if (_checklist.isNotEmpty &&
        completedCount == 0 &&
        _overallRemarksController.text.trim().isEmpty) {
      IcueToast.error(
        context,
        'Please mark at least one checklist item or add remarks before completing.',
      );
      return;
    }

    _update(() => _isSubmitting = true);
    try {
      showBusyDialog(context, 'Uploading photos and completing task...');

      // 1. Upload Before photos
      final beforeDocIds = await prov.uploadCleaningTaskPhotos(_beforePhotos);

      // 2. Upload After photos
      final afterDocIds = await prov.uploadCleaningTaskPhotos(_afterPhotos);

      // Extract existing remote doc IDs
      final allBeforeIds = <String>[];
      for (final p in task.beforePhotos) {
        if (p is Map && p['DocumentId'] != null) {
          allBeforeIds.add(p['DocumentId'].toString());
        } else if (p is String && p.isNotEmpty) {
          allBeforeIds.add(p);
        }
      }
      allBeforeIds.addAll(beforeDocIds);

      final allAfterIds = <String>[];
      for (final p in task.afterPhotos) {
        if (p is Map && p['DocumentId'] != null) {
          allAfterIds.add(p['DocumentId'].toString());
        } else if (p is String && p.isNotEmpty) {
          allAfterIds.add(p);
        }
      }
      allAfterIds.addAll(afterDocIds);

      final remarks = _overallRemarksController.text.trim().isNotEmpty
          ? _overallRemarksController.text.trim()
          : 'Cleaning completed as per checklist';

      final checklistResults = _checklist
          .map(
            (c) => {
              'ItemId': c.itemId,
              'Name': c.name,
              'Completed': c.completed,
              'Remarks': c.remarks,
            },
          )
          .toList();

      // 3. Complete Cleaning Task API
      if (!mounted) return;
      final success = await reportTaskResult(
        context,
        prov,
        prov.completeCleaningTask(
          task.id ?? widget.taskId,
          remarks,
          checklistResults,
          allBeforeIds,
          allAfterIds,
        ),
      );

      if (mounted) {
        hideBusyDialog(context);
        if (success) {
          Navigator.of(context).pop(true);
        }
      }
    } catch (error, stack) {
      reportError(error, stack, 'facility_management.submission');
      if (mounted) {
        hideBusyDialog(context);
        IcueToast.error(context, 'Error completing task.');
      }
    } finally {
      if (mounted) _update(() => _isSubmitting = false);
    }
  }
}
