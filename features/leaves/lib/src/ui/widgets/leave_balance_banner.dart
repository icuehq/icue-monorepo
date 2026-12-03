import 'package:leaves/src/models/leave_balance.dart';
import 'package:material_ui/material_ui.dart';

class LeaveBalanceBanner extends StatelessWidget {
  const LeaveBalanceBanner({
    super.key,
    required this.leave,
    required this.calculatedDays,
    required this.formattedDays,
  });

  final LeaveBalance leave;
  final double calculatedDays;
  final String formattedDays;

  @override
  Widget build(BuildContext context) {
    final available = leave.remainingDays;
    final requested = calculatedDays;
    final projected = available - requested;
    final isExceeded = projected < 0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isExceeded ? const Color(0xFFFEF2F2) : const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isExceeded ? const Color(0xFFFCA5A5) : const Color(0xFFBBF7D0),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isExceeded
                ? Icons.warning_amber_rounded
                : Icons.check_circle_outline_rounded,
            color: isExceeded
                ? const Color(0xFFDC2626)
                : const Color(0xFF16A34A),
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isExceeded
                      ? 'Requested days exceed available quota'
                      : 'Quota validation passed',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isExceeded
                        ? const Color(0xFFB91C1C)
                        : const Color(0xFF15803D),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Available: ${leave.balanceLeave}d • Requesting: ${formattedDays}d • Remaining: ${projected < 0 ? 0 : (projected == projected.roundToDouble() ? projected.toInt() : projected)}d',
                  style: TextStyle(
                    fontSize: 12,
                    color: isExceeded
                        ? const Color(0xFF991B1B)
                        : const Color(0xFF166534),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
