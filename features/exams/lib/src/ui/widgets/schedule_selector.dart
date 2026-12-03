import 'package:exams/src/models/exam_schedule.dart';
import 'package:exams/src/ui/widgets/exam_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';

class ScheduleSelector extends StatelessWidget {
  const ScheduleSelector({
    super.key,
    required this.matchingSchedule,
    required this.selectedSection,
    required this.availableSchedules,
    required this.onChanged,
  });

  final ExamSchedule? matchingSchedule;
  final String? selectedSection;
  final List<ExamSchedule> availableSchedules;
  final void Function(ExamSchedule?) onChanged;

  @override
  Widget build(BuildContext context) {
    return ExamDropdownField<ExamSchedule>(
      label: 'Published Exam Subject',
      value: matchingSchedule,
      isEnabled: selectedSection != null,
      hint: selectedSection == null
          ? 'Select section first'
          : (availableSchedules.isEmpty
                ? 'No published exams found'
                : 'Select published subject'),
      selectedItemBuilder: (context) {
        return availableSchedules.map((s) {
          final title = s.examDate.isNotEmpty
              ? '${s.subject} (${s.examDate})'
              : s.subject;
          return Align(
            alignment: Alignment.centerLeft,
            child: Text(
              title,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.w500,
              ),
            ),
          );
        }).toList();
      },
      items: availableSchedules
          .map(
            (s) => DropdownMenuItem(
              value: s,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      s.subject.isNotEmpty ? s.subject : s.examName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  if (s.examDate.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Text(
                        s.examDate,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }
}
