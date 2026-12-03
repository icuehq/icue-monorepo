import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:home_assignments/src/models/home_assignment.dart';
import 'package:home_assignments/src/models/home_assignment_metadata.dart';
import 'package:home_assignments/src/services/home_assignment_service.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:injectable/injectable.dart';
import 'package:material_ui/material_ui.dart';

@lazySingleton
class HomeAssignmentProvider extends ChangeNotifier {
  HomeAssignmentProvider(this._service);

  List<HomeAssignment> assignments = [];
  final Map<String, String> cachedDocumentImages = {};
  bool loading = false;
  bool loadingImages = false;
  HomeAssignmentMetadata? metadata;
  int? selectedClassId;
  DateTime selectedDate = DateTime.now();
  String? selectedSection;
  String? selectedStandard;
  String? selectedSubject;
  int? selectedSubjectId;
  bool submitting = false;

  final HomeAssignmentService _service;

  void setFilter({
    DateTime? date,
    int? classId,
    String? standard,
    String? section,
    int? subjectId,
    String? subject,
  }) {
    if (date != null) selectedDate = date;
    if (classId != null) selectedClassId = classId;
    if (standard != null) selectedStandard = standard;
    if (section != null) selectedSection = section;
    selectedSubjectId = subjectId;
    selectedSubject = subject;
    notifyListeners();
  }

  void setSelectedDate(DateTime date) {
    selectedDate = date;
    notifyListeners();
  }

  void resetFilters() {
    selectedDate = DateTime.now();
    selectedClassId = null;
    selectedStandard = null;
    selectedSection = null;
    selectedSubjectId = null;
    selectedSubject = null;
    assignments = [];
    metadata = null;
    notifyListeners();
  }

  Future<void> getHomeAssignments({
    BuildContext? context,
    bool isRefresh = false,
  }) async {
    if (selectedClassId == null || selectedSection == null) {
      assignments = [];
      metadata = null;
      notifyListeners();
      return;
    }

    loading = true;
    notifyListeners();

    try {
      final data = await _service.getAssignments({
        'ReportMode': 'bydate',
        'FromDate': selectedDate.toUsDate(),
        'ClassId': selectedClassId,
        'Section': selectedSection,
        if (selectedSubjectId != null && selectedSubjectId! > 0)
          'SubjectId': selectedSubjectId,
        'PageSize': 50,
        'PageNumber': 1,
      });
      assignments = data.data;
      metadata = data.metadata;

      // Fetch image URLs for all uncached document IDs
      final uncached = assignments
          .expand((a) => a.images)
          .where((id) => id.isNotEmpty && !cachedDocumentImages.containsKey(id))
          .toSet()
          .toList();
      if (uncached.isNotEmpty) {
        unawaited(fetchImagesForDocumentIds(uncached));
      }
    } catch (error, stack) {
      reportError(error, stack, 'HomeAssignmentProvider.getHomeAssignments');
      assignments = [];
      metadata = null;
      if (context != null && context.mounted) {
        IcueToast.error(
          context,
          'Failed to fetch home assignments. Please try again.',
        );
      }
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> fetchImagesForDocumentIds(List<String> docIds) async {
    if (docIds.isEmpty) return;

    loadingImages = true;
    notifyListeners();

    try {
      final data = await _service.getImages(docIds);
      for (final item in data.images) {
        if (item.documentId.isNotEmpty && item.imageUrl.isNotEmpty) {
          cachedDocumentImages[item.documentId] = item.imageUrl;
        }
      }
    } catch (error, stack) {
      reportError(error, stack, 'HomeAssignmentProvider.fetchImages');
    } finally {
      loadingImages = false;
      notifyListeners();
    }
  }

  Future<bool> createHomeWork({
    required BuildContext context,
    required int classId,
    required String section,
    required String standard,
    required int subjectId,
    required String subject,
    required DateTime submissionDate,
    required String work,
    List<IcuePickedFile> files = const [],
  }) async {
    submitting = true;
    notifyListeners();
    IcueLoadingDialog.show(context, 'Submitting homework... Please wait...');

    try {
      final formData = FormData.fromMap({
        'ClassId': classId.toString(),
        'Section': section,
        'Standard': standard,
        'SubjectId': subjectId.toString(),
        'Subject': subject,
        'SubmissionDate': submissionDate.toUsDate(),
        'Work': work,
      });

      formData.files.addAll([
        for (final file in files)
          MapEntry(
            'Files',
            MultipartFile.fromBytes(file.bytes, filename: file.name),
          ),
      ]);

      final result = await _service.create(formData);
      if (context.mounted) {
        if (result.saved) {
          IcueToast.success(
            context,
            result.message.isNotEmpty
                ? result.message
                : 'Homework created successfully!',
          );
        } else {
          IcueToast.error(
            context,
            result.message.isNotEmpty
                ? result.message
                : 'Failed to save Homework.',
          );
        }
      }
      // Refresh homework list for the current class & section
      if (result.saved && context.mounted) {
        await getHomeAssignments(context: context);
      }
      return result.saved;
    } catch (error, stack) {
      reportError(error, stack, 'HomeAssignmentProvider.createHomeWork');
      if (context.mounted) {
        IcueToast.error(context, 'Failed to save Homework. Please try again.');
      }
      return false;
    } finally {
      if (context.mounted) {
        IcueLoadingDialog.hide(context);
      }
      submitting = false;
      notifyListeners();
    }
  }
}
