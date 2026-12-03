import 'dart:async';

import 'package:facility_management/src/models/facility_task.dart';
import 'package:facility_management/src/providers/facility_provider.dart';
import 'package:facility_management/src/ui/facility_routes.dart';
import 'package:facility_management/src/ui/widgets/facility_dates.dart';
import 'package:facility_management/src/ui/widgets/facility_feedback.dart';
import 'package:facility_management/src/ui/widgets/fail_cleaning_task_dialog.dart';
import 'package:facility_management/src/ui/widgets/skip_cleaning_task_dialog.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FacilityTaskCard extends StatelessWidget {
  const FacilityTaskCard({
    required this.task,
    required this.onChanged,
    super.key,
  });

  final FacilityTask task;

  /// Called after an action changed the task, to reload the list.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = task.taskStatus;
    final statusColor = status.color;
    final statusIcon = status.icon;
    final isPending = status.isPending;
    final isInProgress = status.isInProgress;
    final taskId = task.id;

    final timeRange =
        (task.scheduledStartTime?.isNotEmpty == true &&
            task.scheduledEndTime?.isNotEmpty == true)
        ? '${task.scheduledStartTime} - ${task.scheduledEndTime}'
        : task.scheduledStartTime;

    return Material(
      color: theme.colorScheme.surface,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.03),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          if (taskId != null) {
            await context.push(FacilityRoutes.taskDetailFor(taskId));
            if (context.mounted) onChanged();
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Top Row: Task Name & Status Badge
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.scheduleName ??
                              'Cleaning Task #${task.id ?? ''}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (task.assignedUser?.isNotEmpty == true) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.person_outline,
                                size: 14,
                                color: Colors.grey.shade600,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Assigned to: ${task.assignedUser}${task.assignedRole?.isNotEmpty == true ? ' (${task.assignedRole})' : ''}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, size: 13, color: statusColor),
                        const SizedBox(width: 4),
                        Text(
                          status.label,
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // 2. Metadata Row: Time & Template Version
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (timeRange?.isNotEmpty == true)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 13,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          timeRange ?? '',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 13,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        task.scheduledDate.formattedFullDate(fallback: ''),
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const Divider(height: 18),

              // 3. Action Buttons Row
              if (taskId != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (isPending) ...[
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: Size.zero,
                          foregroundColor: const Color(0xFFEA580C),
                          side: const BorderSide(color: Color(0xFFFDBA74)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          showDialog<void>(
                            context: context,
                            builder: (_) => SkipCleaningTaskDialog(
                              taskId: taskId,
                              taskName: task.scheduleName ?? '',
                              onConfirm: (reason) async {
                                final prov = context.read<FacilityProvider>();
                                await reportTaskResult(
                                  context,
                                  prov,
                                  prov.skipCleaningTask(
                                    taskId: taskId,
                                    remarks: reason,
                                  ),
                                );
                                onChanged();
                              },
                            ),
                          );
                        },
                        child: const Text(
                          'Skip',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: Size.zero,
                          backgroundColor: theme.colorScheme.primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow, size: 15),
                        label: const Text(
                          'Start Task',
                          style: TextStyle(fontSize: 12),
                        ),
                        onPressed: () async {
                          final prov = context.read<FacilityProvider>();
                          final success = await reportTaskResult(
                            context,
                            prov,
                            prov.startCleaningTask(taskId),
                          );
                          if (success && context.mounted) {
                            onChanged();
                            unawaited(
                              context.push(
                                FacilityRoutes.taskDetailFor(taskId),
                              ),
                            );
                          }
                        },
                      ),
                    ] else if (isInProgress) ...[
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: Size.zero,
                          foregroundColor: const Color(0xFFDC2626),
                          side: const BorderSide(color: Color(0xFFFCA5A5)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          showDialog<void>(
                            context: context,
                            builder: (_) => FailCleaningTaskDialog(
                              taskId: taskId,
                              taskName: task.scheduleName ?? '',
                              onConfirm: (reason) async {
                                final prov = context.read<FacilityProvider>();
                                await reportTaskResult(
                                  context,
                                  prov,
                                  prov.failCleaningTask(
                                    taskId: taskId,
                                    remarks: reason,
                                  ),
                                );
                                onChanged();
                              },
                            ),
                          );
                        },
                        child: const Text(
                          'Report Fail',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: Size.zero,
                          backgroundColor: const Color(0xFF10B981),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: const Icon(Icons.check_circle_outline, size: 15),
                        label: const Text(
                          'Complete',
                          style: TextStyle(fontSize: 12),
                        ),
                        onPressed: () async {
                          await context.push(
                            FacilityRoutes.taskDetailFor(taskId),
                          );
                          if (context.mounted) onChanged();
                        },
                      ),
                    ] else ...[
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                        icon: const Icon(Icons.visibility_outlined, size: 15),
                        label: const Text(
                          'View Details',
                          style: TextStyle(fontSize: 12),
                        ),
                        onPressed: () async {
                          await context.push(
                            FacilityRoutes.taskDetailFor(taskId),
                          );
                          if (context.mounted) onChanged();
                        },
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
