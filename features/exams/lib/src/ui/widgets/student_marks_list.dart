import 'package:exams/src/models/exam_marks.dart';
import 'package:exams/src/models/exam_schedule.dart';
import 'package:exams/src/ui/marks_entry_fields.dart';
import 'package:exams/src/ui/widgets/no_students_view.dart';
import 'package:exams/src/ui/widgets/student_marks_card.dart';
import 'package:material_ui/material_ui.dart';

class StudentMarksList extends StatelessWidget {
  const StudentMarksList({
    super.key,
    required this.filteredStudents,
    required this.theme,
    required this.savingStudentIds,
    required this.fields,
    required this.schedule,
    required this.handleStudentSaveOrCorrection,
    required this.saveSingleStudent,
    required this.focusNextStudentMark,
  });

  final List<ExamStudent> filteredStudents;
  final ThemeData theme;
  final Set<int> savingStudentIds;
  final MarksEntryFields fields;
  final ExamSchedule schedule;
  final Future<void> Function(ExamStudent) handleStudentSaveOrCorrection;
  final Future<void> Function(ExamStudent, {bool isAutoSave}) saveSingleStudent;
  final void Function(int, List<ExamStudent>) focusNextStudentMark;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: filteredStudents.isEmpty
          ? const NoStudentsView()
          : LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 700;
                if (isWide) {
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 1.6,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                        ),
                    itemCount: filteredStudents.length,
                    itemBuilder: (ctx, i) {
                      return StudentMarksCard(
                        student: filteredStudents[i],
                        visibleList: filteredStudents,
                        theme: theme,
                        savingStudentIds: savingStudentIds,
                        fields: fields,
                        schedule: schedule,
                        handleStudentSaveOrCorrection:
                            handleStudentSaveOrCorrection,
                        saveSingleStudent: saveSingleStudent,
                        focusNextStudentMark: focusNextStudentMark,
                      );
                    },
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: filteredStudents.length,
                  separatorBuilder: (ctx, i) => const SizedBox(height: 12),
                  itemBuilder: (ctx, i) {
                    return StudentMarksCard(
                      student: filteredStudents[i],
                      visibleList: filteredStudents,
                      theme: theme,
                      savingStudentIds: savingStudentIds,
                      fields: fields,
                      schedule: schedule,
                      handleStudentSaveOrCorrection:
                          handleStudentSaveOrCorrection,
                      saveSingleStudent: saveSingleStudent,
                      focusNextStudentMark: focusNextStudentMark,
                    );
                  },
                );
              },
            ),
    );
  }
}
