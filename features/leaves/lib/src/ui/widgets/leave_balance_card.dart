import 'package:leaves/src/models/leave_balance.dart';
import 'package:leaves/src/ui/widgets/leave_metric_column.dart';
import 'package:material_ui/material_ui.dart';

class LeaveBalanceCard extends StatelessWidget {
  const LeaveBalanceCard({
    super.key,
    required this.leave,
    required this.getColorForLeave,
    required this.getIconForLeave,
  });

  final LeaveBalance leave;
  final Color Function(String) getColorForLeave;
  final IconData Function(String) getIconForLeave;

  @override
  Widget build(BuildContext context) {
    final themeColor = getColorForLeave(leave.leavetype);
    final icon = getIconForLeave(leave.leavetype);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: themeColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 22, color: themeColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              leave.leavetype,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: leave.isEmpAccess
                                  ? const Color(0xFFECFDF5)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              leave.isEmpAccess ? 'Accessible' : 'Restricted',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: leave.isEmpAccess
                                    ? const Color(0xFF059669)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (leave.description != null &&
                          leave.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          leave.description!.trim(),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: LeaveMetricColumn(
                    label: 'Allocated',
                    value: '${leave.noOfDays} d',
                    color: const Color(0xFF334155),
                  ),
                ),
                Container(height: 24, width: 1, color: const Color(0xFFE2E8F0)),
                Expanded(
                  child: LeaveMetricColumn(
                    label: 'Taken',
                    value: '${leave.leaveTaken} d',
                    color: const Color(0xFFD97706),
                  ),
                ),
                Container(height: 24, width: 1, color: const Color(0xFFE2E8F0)),
                Expanded(
                  child: LeaveMetricColumn(
                    label: 'Balance',
                    value: '${leave.balanceLeave} d',
                    color: const Color(0xFF059669),
                    isHighlight: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
