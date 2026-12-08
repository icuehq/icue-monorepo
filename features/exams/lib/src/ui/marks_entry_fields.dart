import 'package:exams/src/models/exam_marks.dart';
import 'package:material_ui/material_ui.dart';

/// Text fields, focus nodes and last-saved marks behind the marks entry rows.
class MarksEntryFields {
  final Map<int, TextEditingController> marksControllers = {};
  final Map<int, FocusNode> marksFocusNodes = {};
  final Map<int, TextEditingController> remarksControllers = {};
  final Map<int, FocusNode> remarksFocusNodes = {};
  final Map<int, num?> originalMarks = {};
  final Map<int, String> originalStatus = {};
  final Set<int> _studentsWithExistingMarks = {};
  final Set<int> _pendingCorrectionStudentIds = {};

  bool isBlocked(ExamStudent student) =>
      _pendingCorrectionStudentIds.contains(student.studentId) ||
      student.isCorrectionPending;

  bool hasExistingMarks(ExamStudent student) =>
      _studentsWithExistingMarks.contains(student.studentId) ||
      student.hasExistingMarks;

  bool hasMarksChanged(ExamStudent student) {
    final marksText = marksControllers[student.studentId]?.text.trim() ?? '';
    final currentMarks = (student.status == 'ABSENT' || student.status == 'NA')
        ? null
        : num.tryParse(marksText);
    return currentMarks != originalMarks[student.studentId] ||
        student.status != (originalStatus[student.studentId] ?? 'PRESENT');
  }

  /// Remembers [student]'s marks as the saved ones.
  void markSaved(ExamStudent student) {
    _studentsWithExistingMarks.add(student.studentId);
    originalMarks[student.studentId] = student.marks;
    originalStatus[student.studentId] = student.status;
  }

  void markCorrectionPending(int studentId) =>
      _pendingCorrectionStudentIds.add(studentId);

  /// Creates or refreshes each student's fields; [onFocusLost] drives auto-save.
  void sync(
    List<ExamStudent> students, {
    required void Function(int studentId) onFocusLost,
  }) {
    for (final s in students) {
      if (s.hasExistingMarks ||
          (s.isSaved &&
              (s.marks != null || s.status == 'ABSENT' || s.status == 'NA'))) {
        markSaved(s);
      }
      if (s.isCorrectionPending) markCorrectionPending(s.studentId);

      final marksText =
          (s.status == 'ABSENT' || s.status == 'NA' || s.marks == null)
          ? ''
          : s.marks.toString();
      _syncText(marksControllers, marksFocusNodes, s.studentId, marksText);
      _syncText(
        remarksControllers,
        remarksFocusNodes,
        s.studentId,
        s.remarks ?? '',
      );
      for (final nodes in [marksFocusNodes, remarksFocusNodes]) {
        nodes.putIfAbsent(s.studentId, () {
          final node = FocusNode();
          node.addListener(() {
            if (!node.hasFocus) onFocusLost(s.studentId);
          });
          return node;
        });
      }
    }
  }

  /// A field being typed in keeps its text.
  void _syncText(
    Map<int, TextEditingController> controllers,
    Map<int, FocusNode> focusNodes,
    int studentId,
    String text,
  ) {
    final controller = controllers[studentId];
    if (controller == null) {
      controllers[studentId] = TextEditingController(text: text);
    } else if (focusNodes[studentId]?.hasFocus != true &&
        controller.text != text) {
      controller.text = text;
    }
  }

  void dispose() {
    for (final c in [
      ...marksControllers.values,
      ...remarksControllers.values,
    ]) {
      c.dispose();
    }
    for (final f in [...marksFocusNodes.values, ...remarksFocusNodes.values]) {
      f.dispose();
    }
  }
}

/// [students] matching the search text and the `ALL`/`PENDING`/status tab.
List<ExamStudent> filterExamStudents(
  List<ExamStudent> students, {
  required String query,
  required String status,
}) {
  final q = query.toLowerCase().trim();
  return students.where((s) {
    final matches =
        q.isEmpty ||
        s.name.toLowerCase().contains(q) ||
        (s.rollNo?.toLowerCase().contains(q) ?? false) ||
        (s.admissionNumber?.toLowerCase().contains(q) ?? false);
    return matches &&
        switch (status) {
          'PENDING' =>
            s.marks == null && s.status != 'ABSENT' && s.status != 'NA',
          'PRESENT' => s.status == 'PRESENT' && s.marks != null,
          'ABSENT' || 'NA' => s.status == status,
          _ => true,
        };
  }).toList();
}
