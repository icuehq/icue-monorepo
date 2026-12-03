import 'package:auth/auth.dart';
import 'package:collection/collection.dart';
import 'package:exams/src/models/exam_schedule.dart';
import 'package:exams/src/providers/exam_provider.dart';
import 'package:exams/src/ui/exam_helpers.dart';
import 'package:exams/src/ui/student_marks_entry_page.dart';
import 'package:exams/src/ui/widgets/entry_class_section_row.dart';
import 'package:exams/src/ui/widgets/entry_year_exam_row.dart';
import 'package:exams/src/ui/widgets/schedule_selector.dart';
import 'package:exams/src/ui/widgets/selected_schedule_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class MarksEntryPage extends StatefulWidget {
  const MarksEntryPage({super.key});

  @override
  State<MarksEntryPage> createState() => _MarksEntryPageState();
}

class _MarksEntryPageState extends State<MarksEntryPage> {
  String selectedAcademicYear = ExamHelpers.getCurrentAcademicYear();
  String? selectedExamName;
  ExamClassOption? selectedClass;
  String? selectedSection;
  ExamSchedule? selectedSchedule;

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

    // If a schedule was pre-selected from schedules page
    if (examProvider.selectedSchedule != null) {
      final s = examProvider.selectedSchedule!;
      selectedAcademicYear = s.academicYear;
      selectedExamName = s.examName.isNotEmpty ? s.examName : null;
      selectedClass = classes.firstWhereOrNull((c) => c.classId == s.classId);
      selectedSection = s.section.isNotEmpty ? s.section : null;
      selectedSchedule = s;
    } else {
      examProvider.clearSchedules();
    }
  }

  Future<void> _fetchSchedules() async {
    final examProvider = context.read<ExamProvider>();

    final hasExam = selectedExamName != null && selectedExamName!.isNotEmpty;
    final hasClass = selectedClass != null && selectedClass!.classId > 0;
    final hasSection = selectedSection != null && selectedSection!.isNotEmpty;

    // Call getExamSchedules API ONLY when Exam Name, Class, AND Section are all selected
    if (!hasExam || !hasClass || !hasSection) {
      examProvider.clearSchedules();
      if (selectedSchedule != null) {
        setState(() => selectedSchedule = null);
      }
      return;
    }

    await examProvider.getExamSchedules(
      academicYear: selectedAcademicYear,
      examName: selectedExamName!,
      classId: selectedClass!.classId,
      section: selectedSection!,
    );

    if (mounted) {
      if (selectedSchedule != null) {
        final match = examProvider.schedules.firstWhereOrNull(
          (s) => s.id == selectedSchedule!.id,
        );
        final isMatchPublished =
            match != null &&
            (match.status?.trim().toLowerCase() == 'published' ||
                (match.status == null && match.isPublished));
        if (isMatchPublished) {
          setState(() => selectedSchedule = match);
        } else {
          setState(() => selectedSchedule = null);
        }
      } else {
        final published = examProvider.schedules.where((s) {
          final status = s.status?.trim().toLowerCase();
          return status == 'published' || (status == null && s.isPublished);
        }).toList();
        if (published.length == 1) {
          setState(() => selectedSchedule = published.first);
        } else {
          setState(() {});
        }
      }
    }
  }

  void _onContinue() {
    if (selectedSchedule == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentMarksEntryPage(
          schedule: selectedSchedule!,
          academicYear: selectedAcademicYear,
          className: selectedClass?.standard,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final examProvider = context.watch<ExamProvider>();
    context.watch<AuthProvider>();
    final classes = ExamHelpers.getAvailableClasses(context);

    // If user has no assigned classes (e.g. Branch Admin), derive from loaded schedules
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

    if (selectedSchedule != null &&
        selectedClass == null &&
        classes.isNotEmpty) {
      selectedClass = classes.firstWhereOrNull(
        (c) => c.classId == selectedSchedule!.classId,
      );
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

    // Dynamic list of exam names populated from getPrepExams API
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

    // Section options strictly from the selected class
    final List<String> sectionOptions = matchingClass?.sections ?? [];
    final effectiveSection =
        (selectedSection != null && sectionOptions.contains(selectedSection))
        ? selectedSection
        : null;

    // Filter schedules for published exams
    final filteredSchedules = examProvider.schedules.where((s) {
      if (selectedAcademicYear != 'All years' &&
          s.academicYear.isNotEmpty &&
          s.academicYear != selectedAcademicYear) {
        return false;
      }
      if (selectedExamName != null && selectedExamName!.isNotEmpty) {
        if (s.examName.trim().toLowerCase() !=
            selectedExamName!.trim().toLowerCase()) {
          return false;
        }
      }
      if (matchingClass != null && s.classId != matchingClass.classId) {
        return false;
      }
      if (effectiveSection != null &&
          s.section.trim().toLowerCase() !=
              effectiveSection.trim().toLowerCase()) {
        return false;
      }
      return true;
    }).toList();

    // Display data only "Status": "Published"
    final availableSchedules = filteredSchedules.where((s) {
      final status = s.status?.trim().toLowerCase();
      return status == 'published' || (status == null && s.isPublished);
    }).toList();

    final matchingSchedule = availableSchedules.firstWhereOrNull(
      (s) => s.id == selectedSchedule?.id,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(title: const Text('Rapid Marks Entry')),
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
              backgroundColor: theme.primaryColor,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: selectedSchedule == null ? null : _onContinue,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Continue to Enter Marks',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward_rounded, size: 18),
              ],
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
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
                            color: theme.primaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.tune_rounded,
                            size: 20,
                            color: theme.primaryColor,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Exam Configuration',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            Text(
                              'Select exam criteria to load subjects',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        if (examProvider.loading)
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

                    // Academic Year & Exam Name
                    EntryYearExamRow(
                      matchingYear: matchingYear,
                      availableYears: availableYears,
                      selectedExamName: selectedExamName,
                      allExamNames: allExamNames,
                      onYearChanged: (val) {
                        if (val != null && val != selectedAcademicYear) {
                          setState(() {
                            selectedAcademicYear = val;
                            selectedExamName = null;
                            selectedClass = null;
                            selectedSection = null;
                            selectedSchedule = null;
                          });
                          examProvider.clearSchedules();
                          examProvider.getPrepExams(val);
                        }
                      },
                      onExamChanged: (val) {
                        setState(() {
                          selectedExamName = val;
                          selectedSchedule = null;
                        });
                        // Only fetch schedules if both class and section are also selected
                        if (selectedClass != null && selectedSection != null) {
                          _fetchSchedules();
                        } else {
                          examProvider.clearSchedules();
                        }
                      },
                    ),

                    const SizedBox(height: 14),

                    // Class & Section
                    EntryClassSectionRow(
                      matchingClass: matchingClass,
                      classes: classes,
                      effectiveSection: effectiveSection,
                      selectedClass: selectedClass,
                      sectionOptions: sectionOptions,
                      onClassChanged: (val) {
                        setState(() {
                          selectedClass = val;
                          selectedSection =
                              null; // Reset section when class changes
                          selectedSchedule = null;
                        });
                        examProvider.clearSchedules();
                        // Do not fetch schedules yet; wait until section is selected!
                      },
                      onSectionChanged: (val) {
                        if (val != null) {
                          setState(() {
                            selectedSection = val;
                            selectedSchedule = null;
                          });
                          // Section selected! Now fetch schedules
                          _fetchSchedules();
                        }
                      },
                    ),

                    const SizedBox(height: 14),

                    // Published Exam Schedule Field
                    ScheduleSelector(
                      matchingSchedule: matchingSchedule,
                      selectedSection: selectedSection,
                      availableSchedules: availableSchedules,
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            selectedSchedule = val;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Exam Preview Summary Card
            if (selectedSchedule != null)
              SelectedScheduleCard(
                theme: theme,
                selectedSchedule: selectedSchedule,
                selectedClass: selectedClass,
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.arrow_upward_rounded,
                      size: 36,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Select an exam to get started',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Choose Exam Name, Class, and Section above.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
