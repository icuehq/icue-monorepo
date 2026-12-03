import 'package:exams/src/ui/exam_helpers.dart';
import 'package:exams/src/ui/widgets/exam_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';

class ResultClassSectionRow extends StatelessWidget {
  const ResultClassSectionRow({
    super.key,
    required this.matchingClass,
    required this.classes,
    required this.effectiveSection,
    required this.sectionOptions,
    required this.onClassChanged,
    required this.onSectionChanged,
  });

  final ExamClassOption? matchingClass;
  final List<ExamClassOption> classes;
  final String? effectiveSection;
  final List<String> sectionOptions;
  final void Function(ExamClassOption?) onClassChanged;
  final void Function(String?) onSectionChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 600;

        final classField = ExamDropdownField<ExamClassOption>(
          label: 'Class / Standard',
          value: matchingClass,
          hint: classes.isEmpty ? 'No classes found' : 'Select class',
          isEnabled: classes.isNotEmpty,
          selectedItemBuilder: (context) {
            return classes.map((c) {
              return Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  c.standard,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w400,
                  ),
                ),
              );
            }).toList();
          },
          items: classes.map((c) {
            final isSelected = c.classId == matchingClass?.classId;
            return DropdownMenuItem(
              value: c,
              child: Row(
                children: [
                  if (isSelected) ...[
                    const Icon(Icons.check, size: 16, color: Color(0xFF1E293B)),
                    const SizedBox(width: 8),
                  ] else ...[
                    const SizedBox(width: 24),
                  ],
                  Text(
                    c.standard,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: onClassChanged,
        );

        final sectionField = ExamDropdownField<String>(
          label: 'Section',
          value: effectiveSection,
          hint: sectionOptions.isEmpty ? 'No sections' : 'Select section',
          isEnabled: sectionOptions.isNotEmpty,
          selectedItemBuilder: (context) {
            return sectionOptions.map((sec) {
              return Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Section $sec',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w400,
                  ),
                ),
              );
            }).toList();
          },
          items: sectionOptions.map((sec) {
            final isSelected = sec == effectiveSection;
            return DropdownMenuItem(
              value: sec,
              child: Row(
                children: [
                  if (isSelected) ...[
                    const Icon(Icons.check, size: 16, color: Color(0xFF1E293B)),
                    const SizedBox(width: 8),
                  ] else ...[
                    const SizedBox(width: 24),
                  ],
                  Text(
                    'Section $sec',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: onSectionChanged,
        );

        if (isCompact) {
          return Column(
            children: [classField, const SizedBox(height: 14), sectionField],
          );
        }

        return Row(
          children: [
            Expanded(child: classField),
            const SizedBox(width: 14),
            Expanded(child: sectionField),
          ],
        );
      },
    );
  }
}
