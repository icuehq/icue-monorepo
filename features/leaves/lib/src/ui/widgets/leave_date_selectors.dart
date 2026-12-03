import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

class LeaveDateSelectors extends StatelessWidget {
  const LeaveDateSelectors({
    super.key,
    required this.selectFromDate,
    required this.fromDate,
    required this.isHalfDay,
    required this.selectToDate,
    required this.toDate,
  });

  final Future<void> Function(BuildContext) selectFromDate;
  final DateTime fromDate;
  final bool isHalfDay;
  final Future<void> Function(BuildContext) selectToDate;
  final DateTime toDate;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // From Date
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => selectFromDate(context),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'From Date',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: Color(0xFF0284C7),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          (fromDate).toDisplayDate(),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),

        // To Date
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: isHalfDay ? null : () => selectToDate(context),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isHalfDay ? const Color(0xFFF1F5F9) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isHalfDay ? 'To Date (Half Day)' : 'To Date',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.event_available_rounded,
                        size: 16,
                        color: isHalfDay
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF0284C7),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          (isHalfDay ? fromDate : toDate).toDisplayDate(),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isHalfDay
                                ? const Color(0xFF64748B)
                                : const Color(0xFF0F172A),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
