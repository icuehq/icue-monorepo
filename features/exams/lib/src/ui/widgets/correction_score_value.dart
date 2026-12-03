import 'package:material_ui/material_ui.dart';

class CorrectionScoreValue extends StatelessWidget {
  const CorrectionScoreValue({
    super.key,
    required this.status,
    this.marks,
    required this.maxMarks,
    required this.isRequested,
    required this.primaryColor,
  });

  final String status;
  final num? marks;
  final num maxMarks;
  final bool isRequested;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    if (status == 'ABSENT') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFEE2E2),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Text(
          'ABSENT',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFFB91C1C),
          ),
        ),
      );
    }
    if (status == 'NA') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Text(
          'N/A',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF475569),
          ),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          '${marks ?? (isRequested ? 0 : '-')}',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: isRequested ? primaryColor : const Color(0xFF1E293B),
          ),
        ),
        Text(
          ' / $maxMarks',
          style: TextStyle(
            fontSize: 12,
            fontWeight: isRequested ? FontWeight.w600 : FontWeight.w500,
            color: isRequested
                ? primaryColor.withValues(alpha: 0.75)
                : const Color(0xFF64748B),
          ),
        ),
      ],
    );
  }
}
