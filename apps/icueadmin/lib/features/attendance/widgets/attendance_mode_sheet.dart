import 'package:attendance/attendance.dart';
import 'package:auth/auth.dart';
import 'package:material_ui/material_ui.dart';

class AttendanceModeSheet extends StatelessWidget {
  const AttendanceModeSheet({super.key, this.settings});

  final AttendanceSettings? settings;

  /// Manual-only branches skip the sheet; facial-only hide the manual card.
  static Future<AttendanceModeOption?> show(
    BuildContext context, {
    AttendanceSettings? settings,
  }) {
    if (settings != null && !settings.allowsFacial) {
      return Future.value(AttendanceModeOption.manual);
    }
    return showModalBottomSheet<AttendanceModeOption>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AttendanceModeSheet(settings: settings),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.how_to_reg_rounded,
                    color: theme.colorScheme.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Select Attendance Mode',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Choose how you want to record attendance',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (settings?.allowsManual ?? true) ...[
              _buildOptionCard(
                context: context,
                icon: Icons.swipe_rounded,
                iconColor: theme.colorScheme.primary,
                title: 'Manual Swiping',
                subtitle:
                    'Mark student-by-student with interactive card swipes',
                option: AttendanceModeOption.manual,
              ),
              const SizedBox(height: 12),
            ],
            _buildOptionCard(
              context: context,
              icon: Icons.videocam_rounded,
              iconColor: const Color(0xFF6366F1),
              title: 'Live Camera Scan',
              subtitle: 'Automated video sweep across classroom for real-time face matching',
              option: AttendanceModeOption.sdkLive,
              isBadge: true,
              badgeText: 'AUTOMATED',
            ),
            const SizedBox(height: 12),
            _buildOptionCard(
              context: context,
              icon: Icons.groups_rounded,
              iconColor: const Color(0xFF0EA5E9),
              title: 'Multi-Photo Group Scan',
              subtitle:
                  'Capture small group snapshot photos to identify clusters',
              option: AttendanceModeOption.sdkPhoto,
              isBadge: true,
              badgeText: 'GROUP SCAN',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionCard({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required AttendanceModeOption option,
    bool isBadge = false,
    String? badgeText,
  }) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => Navigator.pop(context, option),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            color: Colors.grey.shade50,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (isBadge && badgeText != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.deepPurple.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: Colors.deepPurple.shade200,
                              ),
                            ),
                            child: Text(
                              badgeText,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.deepPurple.shade700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.primary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
