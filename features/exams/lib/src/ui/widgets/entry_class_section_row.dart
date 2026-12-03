import 'package:exams/src/ui/exam_helpers.dart';
import 'package:exams/src/ui/widgets/exam_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';

class EntryClassSectionRow extends StatelessWidget {
  const EntryClassSectionRow({
    super.key,
    required this.matchingClass,
    required this.classes,
    required this.effectiveSection,
    required this.selectedClass,
    required this.sectionOptions,
    required this.onClassChanged,
    required this.onSectionChanged,
  });

  final ExamClassOption? matchingClass;
  final List<ExamClassOption> classes;
  final String? effectiveSection;
  final ExamClassOption? selectedClass;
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
          hint: 'Select class',
          items: classes
              .map((c) => DropdownMenuItem(value: c, child: Text(c.standard)))
              .toList(),
          onChanged: onClassChanged,
        );

        final sectionField = ExamDropdownField<String>(
          label: 'Section',
          value: effectiveSection,
          isEnabled: selectedClass != null,
          hint: selectedClass == null
              ? 'Select class first'
              : (sectionOptions.isEmpty ? 'No sections' : 'Select section'),
          items: sectionOptions
              .map((sec) => DropdownMenuItem(value: sec, child: Text(sec)))
              .toList(),
          onChanged: onSectionChanged,
        );

        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [classField, const SizedBox(height: 14), sectionField],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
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
