import 'package:exams/src/ui/widgets/exam_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:routes/routes.dart';

class ResultStudentFilter extends StatelessWidget {
  const ResultStudentFilter({
    super.key,
    required this.selectedStudentId,
    required this.classStudents,
    required this.onChanged,
  });

  final int? selectedStudentId;
  final List<StudentData> classStudents;
  final void Function(int?) onChanged;

  @override
  Widget build(BuildContext context) {
    return ExamDropdownField<int?>(
      label: 'Student',
      value: selectedStudentId,
      hint: 'All students',
      selectedItemBuilder: (context) {
        final items = <int?, String>{null: 'All students'};
        for (final s in classStudents) {
          items[s.id] = s.name;
        }
        return items.entries.map((e) {
          return Align(
            alignment: Alignment.centerLeft,
            child: Text(
              e.value,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.w400,
              ),
            ),
          );
        }).toList();
      },
      items: [
        const DropdownMenuItem<int?>(
          child: Row(
            children: [
              Icon(
                Icons.people_alt_outlined,
                size: 16,
                color: Color(0xFF64748B),
              ),
              SizedBox(width: 8),
              Text(
                'All students',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1E293B),
                ),
              ),
            ],
          ),
        ),
        ...classStudents.map((s) {
          final isSelected = s.id == selectedStudentId;
          final roll = s.rollNo.isNotEmpty ? ' (Roll: ${s.rollNo})' : '';
          return DropdownMenuItem<int?>(
            value: s.id,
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
                    '${s.name}$roll',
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
        }),
      ],
      onChanged: onChanged,
    );
  }
}
