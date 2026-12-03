import 'package:exams/src/ui/widgets/exam_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';

class ResultYearExamRow extends StatelessWidget {
  const ResultYearExamRow({
    super.key,
    required this.matchingYear,
    required this.availableYears,
    required this.allExamNames,
    required this.selectedExamName,
    required this.onYearChanged,
    required this.onExamChanged,
  });

  final String? matchingYear;
  final List<String> availableYears;
  final List<String> allExamNames;
  final String? selectedExamName;
  final void Function(String?) onYearChanged;
  final void Function(String?) onExamChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 600;

        final academicYearField = ExamDropdownField<String>(
          label: 'Academic Year',
          value: matchingYear,
          hint: 'Select year',
          selectedItemBuilder: (context) {
            return availableYears.map((year) {
              return Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  year,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w400,
                  ),
                ),
              );
            }).toList();
          },
          items: availableYears.map((year) {
            final isSelected = year == matchingYear;
            return DropdownMenuItem(
              value: year,
              child: Row(
                children: [
                  if (isSelected) ...[
                    const Icon(Icons.check, size: 16, color: Color(0xFF1E293B)),
                    const SizedBox(width: 8),
                  ] else ...[
                    const SizedBox(width: 24),
                  ],
                  Text(
                    year,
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
          onChanged: onYearChanged,
        );

        final examNameField = ExamDropdownField<String>(
          label: 'Exam Name',
          value: allExamNames.contains(selectedExamName)
              ? selectedExamName
              : null,
          hint: allExamNames.isEmpty ? 'No exams found' : 'Select exam',
          isEnabled: allExamNames.isNotEmpty,
          selectedItemBuilder: (context) {
            return allExamNames.map((name) {
              return Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w400,
                  ),
                ),
              );
            }).toList();
          },
          items: allExamNames.map((name) {
            final isSelected = name == selectedExamName;
            return DropdownMenuItem(
              value: name,
              child: Row(
                children: [
                  if (isSelected) ...[
                    const Icon(Icons.check, size: 16, color: Color(0xFF1E293B)),
                    const SizedBox(width: 8),
                  ] else ...[
                    const SizedBox(width: 24),
                  ],
                  Expanded(
                    child: Text(
                      name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: const Color(0xFF1E293B),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: onExamChanged,
        );

        if (isCompact) {
          return Column(
            children: [
              academicYearField,
              const SizedBox(height: 14),
              examNameField,
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: academicYearField),
            const SizedBox(width: 14),
            Expanded(child: examNameField),
          ],
        );
      },
    );
  }
}
