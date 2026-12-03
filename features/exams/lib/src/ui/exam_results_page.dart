import 'package:auth/auth.dart';
import 'package:collection/collection.dart';
import 'package:exams/src/providers/exam_provider.dart';
import 'package:exams/src/ui/class_results_page.dart';
import 'package:exams/src/ui/exam_helpers.dart';
import 'package:exams/src/ui/widgets/result_class_section_row.dart';
import 'package:exams/src/ui/widgets/result_student_filter.dart';
import 'package:exams/src/ui/widgets/result_year_exam_row.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:routes/routes.dart';

class ExamResultsPage extends StatefulWidget {
  const ExamResultsPage({super.key});

  @override
  State<ExamResultsPage> createState() => _ExamResultsPageState();
}

class _ExamResultsPageState extends State<ExamResultsPage> {
  String selectedAcademicYear = ExamHelpers.getCurrentAcademicYear();
  String? selectedExamName;
  ExamClassOption? selectedClass;
  String? selectedSection;
  int? selectedStudentId; // null means 'All students'
  String? selectedStudentName;
  bool _generating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initData();
    });
  }

  void _initData() {
    final examProvider = context.read<ExamProvider>();
    final authProvider = context.read<AuthProvider>();
    final classes = ExamHelpers.getAvailableClasses(context);

    // Fetch prep exams for the Exam Name dropdown
    examProvider.getPrepExams(selectedAcademicYear);

    // Fetch assigned entity classes if not yet loaded
    if (classes.isEmpty && authProvider.assignedEntityClasses.isEmpty) {
      authProvider.getAssignedEntities();
    }
  }

  void _loadStudentsForClass(int classId, String section) {
    final studentsProvider = context.read<RoutesProvider>();
    studentsProvider.fetchStudents(classId, [section]);
  }

  Future<void> _onGenerateResults() async {
    if (selectedClass == null || selectedSection == null) {
      IcueToast.error(
        context,
        'Please select a Class and Section to view results',
      );
      return;
    }

    if (selectedExamName == null || selectedExamName!.trim().isEmpty) {
      IcueToast.error(context, 'Please select an Exam Name to view results');
      return;
    }

    setState(() => _generating = true);
    final examProvider = context.read<ExamProvider>();

    try {
      final results = await examProvider.getExamResults(
        academicYear: selectedAcademicYear,
        examName: selectedExamName!,
        classId: selectedClass!.classId,
        section: selectedSection!,
      );

      if (!mounted) return;

      if (results.isEmpty) {
        IcueToast.error(
          context,
          'No results found for ${selectedClass!.standard} Section $selectedSection',
        );
      }

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ClassResultsPage(
            academicYear: selectedAcademicYear,
            examName: selectedExamName!,
            classOption: selectedClass!,
            section: selectedSection!,
            initialStudentId: selectedStudentId,
            initialStudentName: selectedStudentName,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _generating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final examProvider = context.watch<ExamProvider>();
    final studentsProvider = context.watch<RoutesProvider>();
    context.watch<AuthProvider>();
    final classes = ExamHelpers.getAvailableClasses(context);

    // Fallback if user has no assigned classes in userInfo
    if (classes.isEmpty && examProvider.schedules.isNotEmpty) {
      final scheduleClassesMap = <int, ExamClassOption>{};
      for (final s in examProvider.schedules) {
        if (s.classId > 0) {
          if (!scheduleClassesMap.containsKey(s.classId)) {
            scheduleClassesMap[s.classId] = ExamClassOption(
              classId: s.classId,
              standard: (s.standard != null && s.standard!.isNotEmpty)
                  ? s.standard!
                  : 'Class ${s.classId}',
              sections: s.section.isNotEmpty ? [s.section] : [],
            );
          } else {
            if (s.section.isNotEmpty &&
                !scheduleClassesMap[s.classId]!.sections.contains(s.section)) {
              scheduleClassesMap[s.classId]!.sections.add(s.section);
            }
          }
        }
      }
      classes.addAll(scheduleClassesMap.values);
    }

    final matchingClass = classes.firstWhereOrNull(
      (c) => c.classId == selectedClass?.classId,
    );

    final availableYears = ExamHelpers.getAvailableAcademicYears(
      includeAll: false,
    );
    if (!availableYears.contains(selectedAcademicYear)) {
      availableYears.insert(0, selectedAcademicYear);
    }
    final matchingYear = availableYears.contains(selectedAcademicYear)
        ? selectedAcademicYear
        : availableYears.firstOrNull;

    // Available Exam Names from getPrepExams
    final List<String> allExamNames = [];
    for (final e in examProvider.prepExams) {
      final name = e.examName ?? '';
      if (name.isNotEmpty && !allExamNames.contains(name)) {
        allExamNames.add(name);
      }
    }
    if (selectedExamName != null && !allExamNames.contains(selectedExamName)) {
      allExamNames.add(selectedExamName!);
    }

    // Section options
    final List<String> sectionOptions = matchingClass?.sections ?? [];
    final effectiveSection =
        (selectedSection != null && sectionOptions.contains(selectedSection))
        ? selectedSection
        : null;

    // Students for selected class & section
    final List<StudentData> classStudents = studentsProvider.students;
    final isCanGenerate =
        matchingClass != null &&
        effectiveSection != null &&
        selectedExamName != null &&
        selectedExamName!.isNotEmpty;

    // Button color matching Web UI (dark emerald / teal)
    const generateBtnColor = Color(0xFF0F766E);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Class Results',
          style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Colors.grey.shade200)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              backgroundColor: generateBtnColor,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: (isCanGenerate && !_generating && !examProvider.loading)
                ? _onGenerateResults
                : null,
            child: _generating || examProvider.loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.assessment_rounded, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Generate Results',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Configuration Card
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: generateBtnColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.tune_rounded,
                              size: 20,
                              color: generateBtnColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Results Configuration',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              Text(
                                'Select exam criteria to generate class results',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          if (examProvider.loading ||
                              studentsProvider.studentsLoading)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      const SizedBox(height: 16),

                      // 1. Academic Year & Exam Name Row
                      ResultYearExamRow(
                        matchingYear: matchingYear,
                        availableYears: availableYears,
                        allExamNames: allExamNames,
                        selectedExamName: selectedExamName,
                        onYearChanged: (val) {
                          if (val != null && val != selectedAcademicYear) {
                            setState(() {
                              selectedAcademicYear = val;
                              selectedExamName = null;
                            });
                            examProvider.getPrepExams(selectedAcademicYear);
                          }
                        },
                        onExamChanged: (val) {
                          setState(() => selectedExamName = val);
                        },
                      ),

                      const SizedBox(height: 14),

                      // 2. Class / Standard & Section Row
                      ResultClassSectionRow(
                        matchingClass: matchingClass,
                        classes: classes,
                        effectiveSection: effectiveSection,
                        sectionOptions: sectionOptions,
                        onClassChanged: (val) {
                          if (val != null) {
                            setState(() {
                              selectedClass = val;
                              selectedSection = null;
                              selectedStudentId = null;
                              selectedStudentName = null;
                            });
                          }
                        },
                        onSectionChanged: (val) {
                          if (val != null) {
                            setState(() {
                              selectedSection = val;
                              selectedStudentId = null;
                              selectedStudentName = null;
                            });
                            if (matchingClass != null) {
                              _loadStudentsForClass(matchingClass.classId, val);
                            }
                          }
                        },
                      ),

                      const SizedBox(height: 14),

                      // 3. Student Filter Dropdown (matching Web UI)
                      ResultStudentFilter(
                        selectedStudentId: selectedStudentId,
                        classStudents: classStudents,
                        onChanged: (val) {
                          setState(() {
                            selectedStudentId = val;
                            if (val != null) {
                              final match = classStudents.firstWhereOrNull(
                                (s) => s.id == val,
                              );
                              selectedStudentName = match?.name;
                            } else {
                              selectedStudentName = null;
                            }
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Instructional tip / summary
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: Color(0xFF64748B),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isCanGenerate
                            ? 'Ready to generate results for ${matchingClass.standard} Sec $effectiveSection (${selectedExamName!}).'
                            : 'Please select an Exam Name, Class, and Section to generate class results.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF475569),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
