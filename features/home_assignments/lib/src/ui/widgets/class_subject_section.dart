import 'package:auth/auth.dart';
import 'package:home_assignments/src/ui/widgets/class_selection_option.dart';
import 'package:home_assignments/src/ui/widgets/modern_section_card.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

class ClassSubjectSection extends StatelessWidget {
  const ClassSubjectSection({
    super.key,
    required this.theme,
    required this.selectedClassId,
    required this.buildInputDecoration,
    required this.availableClasses,
    required this.selectedSection,
    required this.availableSections,
    required this.availableSubjects,
    required this.selectedSubjectId,
    required this.subjectCustomController,
    required this.selectSubmissionDate,
    required this.submissionDate,
    required this.onClassChanged,
    required this.onSectionChanged,
    required this.onSubjectChanged,
  });

  final ThemeData theme;
  final int? selectedClassId;
  final InputDecoration Function({
    required String labelText,
    required IconData prefixIcon,
    required ThemeData theme,
  })
  buildInputDecoration;
  final List<ClassSelectionOption> availableClasses;
  final String? selectedSection;
  final List<String> availableSections;
  final List<Subject> availableSubjects;
  final int? selectedSubjectId;
  final TextEditingController subjectCustomController;
  final Future<void> Function() selectSubmissionDate;
  final DateTime submissionDate;
  final void Function(int?) onClassChanged;
  final void Function(String?) onSectionChanged;
  final void Function(int?) onSubjectChanged;

  @override
  Widget build(BuildContext context) {
    return ModernSectionCard(
      icon: Icons.tune_rounded,
      title: 'Target & Schedule',
      theme: theme,
      child: Column(
        children: [
          // Row 1: Class & Section side-by-side
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Standard / Class
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<int>(
                  initialValue: selectedClassId,
                  isExpanded: true,
                  decoration: buildInputDecoration(
                    labelText: 'Class',
                    prefixIcon: Icons.school_outlined,
                    theme: theme,
                  ),
                  items: availableClasses.map((c) {
                    return DropdownMenuItem<int>(
                      value: c.classId,
                      child: Text(
                        c.standard,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14),
                      ),
                    );
                  }).toList(),
                  onChanged: onClassChanged,
                ),
              ),

              const SizedBox(width: 10),

              // Section
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  initialValue: selectedSection,
                  isExpanded: true,
                  decoration: buildInputDecoration(
                    labelText: 'Section',
                    prefixIcon: Icons.groups_outlined,
                    theme: theme,
                  ),
                  items: availableSections.map((sec) {
                    return DropdownMenuItem<String>(
                      value: sec,
                      child: Text(
                        'Sec $sec',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14),
                      ),
                    );
                  }).toList(),
                  onChanged: onSectionChanged,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Row 2: Subject & Submission Date
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Subject
              Expanded(
                child: availableSubjects.isNotEmpty
                    ? DropdownButtonFormField<int>(
                        initialValue: selectedSubjectId,
                        isExpanded: true,
                        decoration: buildInputDecoration(
                          labelText: 'Subject',
                          prefixIcon: Icons.menu_book_outlined,
                          theme: theme,
                        ),
                        items: availableSubjects.map((s) {
                          return DropdownMenuItem<int>(
                            value: s.subjectId,
                            child: Text(
                              s.subject,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14),
                            ),
                          );
                        }).toList(),
                        onChanged: onSubjectChanged,
                      )
                    : TextFormField(
                        controller: subjectCustomController,
                        decoration: buildInputDecoration(
                          labelText: 'Subject Name',
                          prefixIcon: Icons.menu_book_outlined,
                          theme: theme,
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Required';
                          }
                          return null;
                        },
                      ),
              ),

              const SizedBox(width: 10),

              // Submission Date
              Expanded(
                child: InkWell(
                  onTap: selectSubmissionDate,
                  borderRadius: BorderRadius.circular(10),
                  child: InputDecorator(
                    decoration: buildInputDecoration(
                      labelText: 'Due Date',
                      prefixIcon: Icons.event_outlined,
                      theme: theme,
                    ),
                    child: Text(
                      submissionDate.toNumericDate(),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
