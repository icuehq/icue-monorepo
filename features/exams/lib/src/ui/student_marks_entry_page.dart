import 'package:collection/collection.dart';
import 'package:exams/src/models/exam_marks.dart';
import 'package:exams/src/models/exam_schedule.dart';
import 'package:exams/src/providers/exam_provider.dart';
import 'package:exams/src/ui/marks_entry_fields.dart';
import 'package:exams/src/ui/widgets/marks_correction_dialog.dart';
import 'package:exams/src/ui/widgets/marks_entry_header.dart';
import 'package:exams/src/ui/widgets/student_marks_list.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class StudentMarksEntryPage extends StatefulWidget {
  const StudentMarksEntryPage({
    super.key,
    required this.schedule,
    required this.academicYear,
    this.className,
  });

  final String academicYear;
  final String? className;
  final ExamSchedule schedule;

  @override
  State<StudentMarksEntryPage> createState() => _StudentMarksEntryPageState();
}

class _StudentMarksEntryPageState extends State<StudentMarksEntryPage> {
  String _filterStatus = 'ALL'; // 'ALL', 'PENDING', 'PRESENT', 'ABSENT'
  final MarksEntryFields _fields = MarksEntryFields();
  final Set<int> _savingStudentIds = {};
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _fields.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadStudents();
    });
  }

  Future<void> _loadStudents() async {
    final examProvider = context.read<ExamProvider>();
    await examProvider.getExamStudents(
      examId: widget.schedule.id,
      academicYear: widget.academicYear,
      classId: widget.schedule.classId,
      section: widget.schedule.section,
    );

    if (mounted) {
      _fields.sync(
        examProvider.students,
        onFocusLost: _onStudentFieldFocusLost,
      );
    }
  }

  Future<void> _onStudentFieldFocusLost(int studentId) async {
    final examProvider = context.read<ExamProvider>();
    final student = examProvider.students.firstWhereOrNull(
      (s) => s.studentId == studentId,
    );
    if (student == null) return;

    // Avoid redundant auto-save if already saving or clean
    if (_savingStudentIds.contains(studentId) || student.isSaved) return;

    // Never auto-save students with existing marks or pending corrections
    if (_fields.hasExistingMarks(student) || _fields.isBlocked(student)) {
      return;
    }

    if (student.status != 'ABSENT' && student.status != 'NA') {
      final ctrl = _fields.marksControllers[studentId];
      final text = ctrl?.text.trim() ?? '';
      if (text.isEmpty && student.marks == null) {
        // Field is empty and no marks were set, don't auto-save
        return;
      }
      final val = num.tryParse(text);
      if (val != null && val > widget.schedule.maximumMarks) {
        // Mark exceeds maximum, do not auto-save invalid score
        return;
      }
    }

    await _saveSingleStudent(student, isAutoSave: true);
  }

  Future<void> _flushPendingMarks() async {
    final examProvider = context.read<ExamProvider>();
    final unsavedList = examProvider.students
        .where(
          (s) =>
              !s.isSaved &&
              !_fields.hasExistingMarks(s) &&
              !_fields.isBlocked(s) &&
              (s.marks != null || s.status == 'ABSENT' || s.status == 'NA'),
        )
        .toList();

    if (unsavedList.isNotEmpty) {
      final validList = unsavedList.where((s) {
        if (s.status == 'ABSENT' || s.status == 'NA') return true;
        return s.marks == null || s.marks! <= widget.schedule.maximumMarks;
      }).toList();

      if (validList.isNotEmpty) {
        await examProvider.saveExamMarks(
          null,
          examId: widget.schedule.id,
          studentList: validList,
          showLoading: false,
        );
      }
    }
  }

  Future<void> _saveAllUnsavedMarks() async {
    final examProvider = context.read<ExamProvider>();
    final unsavedNewList = examProvider.students
        .where(
          (s) =>
              !s.isSaved &&
              !_fields.hasExistingMarks(s) &&
              !_fields.isBlocked(s) &&
              (s.marks != null || s.status == 'ABSENT' || s.status == 'NA'),
        )
        .toList();

    final modifiedExistingList = examProvider.students
        .where(
          (s) =>
              _fields.hasExistingMarks(s) &&
              !_fields.isBlocked(s) &&
              _fields.hasMarksChanged(s),
        )
        .toList();

    if (unsavedNewList.isEmpty) {
      if (modifiedExistingList.isNotEmpty) {
        IcueToast.error(
          context,
          '${modifiedExistingList.length} student(s) have modified marks requiring Principal approval. Please submit correction requests individually.',
        );
      }
      return;
    }

    // Validate marks before batch saving
    for (final s in unsavedNewList) {
      if (s.status != 'ABSENT' && s.status != 'NA') {
        if (s.marks != null && s.marks! > widget.schedule.maximumMarks) {
          IcueToast.error(
            context,
            '${s.name}\'s mark (${s.marks}) exceeds Maximum Marks (${widget.schedule.maximumMarks})',
          );
          _fields.marksFocusNodes[s.studentId]?.requestFocus();
          return;
        }
      }
    }

    setState(() {
      for (final s in unsavedNewList) {
        _savingStudentIds.add(s.studentId);
      }
    });

    try {
      final success = await examProvider.saveExamMarks(
        context,
        examId: widget.schedule.id,
        studentList: unsavedNewList,
      );
      if (success) {
        for (final s in unsavedNewList) {
          _fields.markSaved(s);
        }
      }
      if (modifiedExistingList.isNotEmpty && mounted) {
        IcueToast.error(
          context,
          'Note: ${modifiedExistingList.length} student(s) have modified existing marks. Please submit correction requests individually for approval.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _savingStudentIds.clear();
        });
      }
    }
  }

  Future<void> _saveSingleStudent(
    ExamStudent student, {
    bool isAutoSave = false,
  }) async {
    final examProvider = context.read<ExamProvider>();

    if (student.status != 'ABSENT' && student.status != 'NA') {
      final ctrl = _fields.marksControllers[student.studentId];
      final val = num.tryParse(ctrl?.text.trim() ?? '');
      if (val != null && val > widget.schedule.maximumMarks) {
        if (!isAutoSave) {
          IcueToast.error(
            context,
            '${student.name}\'s mark ($val) exceeds Maximum Marks (${widget.schedule.maximumMarks})',
          );
        }
        _fields.marksFocusNodes[student.studentId]?.requestFocus();
        return;
      }
    }

    setState(() => _savingStudentIds.add(student.studentId));
    try {
      final success = await examProvider.saveExamMarks(
        isAutoSave ? null : context,
        examId: widget.schedule.id,
        studentList: [student],
        showLoading: !isAutoSave,
      );
      if (success) {
        _fields.markSaved(student);
      }
    } finally {
      if (mounted) {
        setState(() => _savingStudentIds.remove(student.studentId));
      }
    }
  }

  Future<void> _handleStudentSaveOrCorrection(ExamStudent student) async {
    if (_fields.isBlocked(student)) {
      IcueToast.error(
        context,
        'A marks correction request is already pending approval for this student.',
      );
      return;
    }

    if (_fields.hasExistingMarks(student)) {
      await showMarksCorrectionDialog(
        student: student,
        context: context,
        fields: _fields,
        schedule: widget.schedule,
        submitMarksCorrection: _submitMarksCorrection,
      );
    } else {
      await _saveSingleStudent(student);
    }
  }

  Future<void> _submitMarksCorrection({
    required ExamStudent student,
    required num? newMarks,
    required String newStatus,
    required String reason,
  }) async {
    final examProvider = context.read<ExamProvider>();
    setState(() => _savingStudentIds.add(student.studentId));

    try {
      final res = await examProvider.requestMarksCorrection(
        context: context,
        examId: widget.schedule.id,
        studentId: student.studentId,
        newMarks: newMarks,
        newStatus: newStatus,
        reason: reason,
      );

      if (mounted) {
        if (res.success && !res.err) {
          setState(() {
            _fields.markCorrectionPending(student.studentId);
            student.isCorrectionPending = true;
            student.isSaved = true;
          });
          _fields.marksFocusNodes[student.studentId]?.unfocus();
        } else if (res.err &&
            res.message.toLowerCase().contains('already pending')) {
          setState(() {
            _fields.markCorrectionPending(student.studentId);
            student.isCorrectionPending = true;
          });
          _fields.marksFocusNodes[student.studentId]?.unfocus();
        }
      }
    } finally {
      if (mounted) {
        setState(() => _savingStudentIds.remove(student.studentId));
      }
    }
  }

  void _focusNextStudentMark(
    int currentStudentId,
    List<ExamStudent> visibleList,
  ) {
    final currentIndex = visibleList.indexWhere(
      (s) => s.studentId == currentStudentId,
    );
    if (currentIndex != -1 && currentIndex + 1 < visibleList.length) {
      for (int i = currentIndex + 1; i < visibleList.length; i++) {
        final next = visibleList[i];
        if (next.status != 'ABSENT' && next.status != 'NA') {
          _fields.marksFocusNodes[next.studentId]?.requestFocus();
          break;
        }
      }
    }
  }

  void _selectFilter(String key) => setState(() => _filterStatus = key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final examProvider = context.watch<ExamProvider>();

    final total = examProvider.students.length;
    final presentCount = examProvider.students
        .where((s) => s.status == 'PRESENT' && s.marks != null)
        .length;
    final absentCount = examProvider.students
        .where((s) => s.status == 'ABSENT')
        .length;
    final naCount = examProvider.students.where((s) => s.status == 'NA').length;
    final enteredCount = presentCount + absentCount + naCount;
    final pendingCount = total - enteredCount;
    final unsavedCount = examProvider.students
        .where(
          (s) =>
              !s.isSaved &&
              !_fields.isBlocked(s) &&
              !_fields.hasExistingMarks(s) &&
              (s.marks != null || s.status == 'ABSENT' || s.status == 'NA'),
        )
        .length;
    final progress = total > 0 ? (enteredCount / total) : 0.0;

    final filteredStudents = filterExamStudents(
      examProvider.students,
      query: _searchQuery,
      status: _filterStatus,
    );

    final displayClass =
        widget.className ??
        (widget.schedule.standard?.isNotEmpty == true
            ? widget.schedule.standard!
            : 'Class ${widget.schedule.classId}');

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        FocusScope.of(context).unfocus();
        await _flushPendingMarks();
        if (context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: SafeArea(
          top: false,
          child: Scaffold(
            backgroundColor: const Color(0xFFF8FAFC),
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () async {
                  FocusScope.of(context).unfocus();
                  await _flushPendingMarks();
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${widget.schedule.subject} Marks',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '$displayClass • Sec ${widget.schedule.section} • Max: ${widget.schedule.maximumMarks}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
              actions: [
                if (unsavedCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.save, size: 16),
                      label: Text(
                        'Save All ($unsavedCount)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onPressed: () => _saveAllUnsavedMarks(),
                    ),
                  ),
              ],
            ),
            body: examProvider.loading
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      // Top Sticky Summary Card & Filter Strip
                      MarksEntryHeader(
                        theme: theme,
                        total: total,
                        enteredCount: enteredCount,
                        pendingCount: pendingCount,
                        presentCount: presentCount,
                        absentCount: absentCount,
                        naCount: naCount,
                        progress: progress,
                        searchController: _searchController,
                        searchQuery: _searchQuery,
                        filterStatus: _filterStatus,
                        selectFilter: _selectFilter,
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        onChanged: (val) => setState(() => _searchQuery = val),
                      ),

                      // Student Cards List
                      StudentMarksList(
                        filteredStudents: filteredStudents,
                        theme: theme,
                        savingStudentIds: _savingStudentIds,
                        fields: _fields,
                        schedule: widget.schedule,
                        handleStudentSaveOrCorrection:
                            _handleStudentSaveOrCorrection,
                        saveSingleStudent: _saveSingleStudent,
                        focusNextStudentMark: _focusNextStudentMark,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
