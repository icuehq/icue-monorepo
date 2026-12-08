import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:facility_management/src/models/cleaning_task_response.dart';
import 'package:facility_management/src/models/facility_task.dart';
import 'package:facility_management/src/models/qr_cleaning_tasks_response.dart';
import 'package:facility_management/src/services/facility_service.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class FacilityProvider extends ChangeNotifier {
  FacilityProvider(this._service, this._userLocalStorage);

  final FacilityService _service;
  final UserLocalStorage _userLocalStorage;

  bool _tasksLoading = false;
  bool _qrTasksLoading = false;
  bool _detailsLoading = false;
  bool _actionLoading = false;

  List<FacilityTask> cleaningTasks = [];
  List<FacilityTask> cleaningTasksQr = [];
  Facility? currentFacilityQr;
  CleaningTask? cleaningTaskDetails;
  final Map<String, String> cachedImages = {};
  final Set<String> _failedImageIds = {};

  /// Why the last call failed; null after a success.
  String? errorMessage;

  /// What to tell the user after a task action succeeded.
  String? successMessage;

  bool get loading =>
      _tasksLoading || _qrTasksLoading || _detailsLoading || _actionLoading;

  Future<void> getCleaningTasks(DateTime scheduledDate) => _run(
    (value) => _tasksLoading = value,
    'Failed to load cleaning tasks',
    () async => cleaningTasks = await _service.getTasks(scheduledDate),
  );

  Future<bool> getCleaningTasksByQR(
    DateTime scheduledDate,
    String qrCode, {
    bool? isBasicFacilityMgmt,
  }) => _run(
    (value) => _qrTasksLoading = value,
    'Failed to load tasks for the scanned QR code',
    () async {
      final data = await _service.getTasksByQrCode(
        date: scheduledDate,
        qrCode: qrCode,
        userId: _userLocalStorage.getUser()?.id ?? 0,
        isBasicFacilityMgmt: isBasicFacilityMgmt,
      );
      cleaningTasksQr = data.tasks;
      currentFacilityQr = data.facility;
    },
  );

  Future<void> getCleaningTaskDetails(int id) => _run(
    (value) => _detailsLoading = value,
    'Failed to load task details',
    () async => cleaningTaskDetails = await _service.getTask(id),
  );

  Future<bool> startCleaningTask(int id) => _taskAction(
    'startCleaningTask',
    {'Id': id},
    success: 'Cleaning task started successfully',
    failure: 'Failed to start cleaning task.',
    onDone: () {
      _setStatus(id, 'InProgress', startedAt: DateTime.now());
      if (cleaningTaskDetails?.id == id) {
        cleaningTaskDetails = cleaningTaskDetails!.copyWith(
          status: 'InProgress',
        );
      }
    },
  );

  Future<bool> completeCleaningTask(
    int id,
    String remarks,
    List<dynamic> checklistResults,
    List<String> beforePhotoIds,
    List<String> afterPhotoIds,
  ) {
    List<Map<String, String>> documents(List<String> ids) => [
      for (final documentId in ids) {'DocumentId': documentId},
    ];
    return _taskAction(
      'completeCleaningTask',
      {
        'Id': id,
        'Remarks': remarks,
        'ChecklistResults': checklistResults,
        'BeforePhotos': documents(beforePhotoIds),
        'AfterPhotos': documents(afterPhotoIds),
      },
      success: 'Cleaning task completed successfully',
      failure: 'Failed to complete cleaning task.',
      onDone: () {
        _setStatus(id, 'Completed');
        if (cleaningTaskDetails?.id == id) {
          cleaningTaskDetails = cleaningTaskDetails!.copyWith(
            status: 'Completed',
            checklistResults: checklistResults,
            beforePhotos: documents(beforePhotoIds),
            afterPhotos: documents(afterPhotoIds),
          );
        }
      },
    );
  }

  Future<bool> skipCleaningTask({
    required int taskId,
    required String remarks,
  }) => _taskAction(
    'skipCleaningTask',
    {'Id': taskId, 'Remarks': remarks.trim()},
    success: 'Cleaning task skipped successfully',
    failure: 'Failed to skip cleaning task.',
    onDone: () {
      _setStatus(taskId, 'Skipped');
      if (cleaningTaskDetails?.id == taskId) {
        cleaningTaskDetails = cleaningTaskDetails!.copyWith(
          status: 'Skipped',
          skipRemarks: remarks.trim(),
          skippedAt: DateTime.now(),
        );
      }
    },
  );

  Future<bool> failCleaningTask({
    required int taskId,
    required String remarks,
  }) => _taskAction(
    'failCleaningTask',
    {'Id': taskId, 'Remarks': remarks.trim()},
    success: 'Cleaning task reported as failed',
    failure: 'Failed to report cleaning task failure.',
    onDone: () {
      _setStatus(taskId, 'Failed');
      if (cleaningTaskDetails?.id == taskId) {
        cleaningTaskDetails = cleaningTaskDetails!.copyWith(
          status: 'Failed',
          skipRemarks: remarks.trim(),
        );
      }
    },
  );

  /// Uploads the photos together; empty when any of them fails.
  Future<List<String>> uploadCleaningTaskPhotos(List<XFile> photos) async {
    try {
      final uploads = await Future.wait([
        for (final (index, photo) in photos.indexed)
          photo.readAsBytes().then(
            (bytes) => _service.uploadPhoto(
              bytes,
              photo.name.isNotEmpty ? photo.name : 'cleaning_photo_$index.jpg',
            ),
          ),
      ]);
      return uploads.expand((ids) => ids).toList();
    } catch (error, stack) {
      reportError(error, stack, 'FacilityProvider.uploadCleaningTaskPhotos');
      errorMessage = 'Failed to upload task photos.';
      return [];
    }
  }

  /// URLs of the given documents; each document is asked for only once.
  Future<Map<String, String>> getImagesByDocumentIds(
    List<String> documentIds,
  ) async {
    final missing = [
      for (final id in documentIds)
        if (!cachedImages.containsKey(id) && !_failedImageIds.contains(id)) id,
    ];
    if (missing.isNotEmpty) {
      try {
        cachedImages.addAll(await _service.getImageUrls(missing));
      } catch (error, stack) {
        reportError(error, stack, 'FacilityProvider.getImagesByDocumentIds');
      }
      _failedImageIds.addAll(
        missing.where((id) => !cachedImages.containsKey(id)),
      );
    }
    return {for (final id in documentIds) id: ?cachedImages[id]};
  }

  Future<bool> _taskAction(
    String endpoint,
    Map<String, dynamic> body, {
    required String success,
    required String failure,
    required VoidCallback onDone,
  }) => _run((value) => _actionLoading = value, failure, () async {
    final message = await _service.postTaskAction(endpoint, body);
    onDone();
    successMessage = message ?? success;
  });

  Future<bool> _run(
    void Function(bool value) setLoading,
    String failure,
    Future<void> Function() call,
  ) async {
    setLoading(true);
    errorMessage = null;
    notifyListeners();
    try {
      await call();
      return true;
    } on FacilityException catch (error) {
      // errors:ok the server's own rejection, shown to the user
      errorMessage = error.message;
      return false;
    } catch (error, stack) {
      reportError(error, stack, 'FacilityProvider');
      errorMessage = failure;
      return false;
    } finally {
      setLoading(false);
      notifyListeners();
    }
  }

  void _setStatus(int taskId, String status, {DateTime? startedAt}) {
    for (final tasks in [cleaningTasks, cleaningTasksQr]) {
      final index = tasks.indexWhere((task) => task.id == taskId);
      if (index != -1) {
        tasks[index] = tasks[index].copyWith(
          status: status,
          startedAt: startedAt,
        );
      }
    }
  }
}
