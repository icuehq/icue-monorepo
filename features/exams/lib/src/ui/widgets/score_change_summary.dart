import 'package:exams/src/models/marks_correction.dart';
import 'package:material_ui/material_ui.dart';

class ScoreChangeSummary extends StatelessWidget {
  const ScoreChangeSummary({super.key, required this.item});

  final MarksCorrectionItem item;

  @override
  Widget build(BuildContext context) {
    final currentDisplay = item.currentStatus == 'ABSENT'
        ? 'ABSENT'
        : item.currentStatus == 'NA'
        ? 'NA'
        : '${item.currentMarks ?? 0}';

    final reqMarks = item.correction?.marks;
    final reqStatus = item.correction?.markStatus;
    final requestedDisplay = reqStatus == 'ABSENT'
        ? 'ABSENT'
        : reqStatus == 'NA'
        ? 'NA'
        : '${reqMarks ?? 0}';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          Column(
            children: [
              const Text(
                'Current',
                style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 2),
              Text(
                currentDisplay,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334155),
                ),
              ),
            ],
          ),
          const Icon(
            Icons.arrow_forward_rounded,
            size: 18,
            color: Color(0xFF94A3B8),
          ),
          Column(
            children: [
              const Text(
                'Requested',
                style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 2),
              Text(
                requestedDisplay,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2563EB),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
