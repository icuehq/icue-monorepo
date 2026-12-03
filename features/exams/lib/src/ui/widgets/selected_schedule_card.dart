import 'package:exams/src/models/exam_schedule.dart';
import 'package:exams/src/ui/exam_helpers.dart';
import 'package:exams/src/ui/widgets/schedule_info_item.dart';
import 'package:material_ui/material_ui.dart';

class SelectedScheduleCard extends StatelessWidget {
  const SelectedScheduleCard({
    super.key,
    required this.theme,
    required this.selectedSchedule,
    required this.selectedClass,
  });

  final ThemeData theme;
  final ExamSchedule? selectedSchedule;
  final ExamClassOption? selectedClass;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.school_outlined,
                  size: 22,
                  color: theme.primaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${selectedSchedule!.examName} • ${selectedSchedule!.subject}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Class ${selectedClass?.standard ?? selectedSchedule!.standard ?? ''} • Section ${selectedSchedule!.section}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF86EFAC)),
                ),
                child: const Text(
                  'Published',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF15803D),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ScheduleInfoItem(
                  label: 'Max Marks',
                  value: selectedSchedule!.maximumMarks.toString(),
                  icon: Icons.star_outline_rounded,
                  color: const Color(0xFF0F172A),
                ),
              ),
              Expanded(
                child: ScheduleInfoItem(
                  label: 'Passing Marks',
                  value: selectedSchedule!.passingMarks.toString(),
                  icon: Icons.check_circle_outline_rounded,
                  color: const Color(0xFFB91C1C),
                ),
              ),
              if (selectedSchedule!.examDate.isNotEmpty)
                Expanded(
                  child: ScheduleInfoItem(
                    label: 'Exam Date',
                    value: selectedSchedule!.examDate,
                    icon: Icons.event_outlined,
                    color: const Color(0xFF334155),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
