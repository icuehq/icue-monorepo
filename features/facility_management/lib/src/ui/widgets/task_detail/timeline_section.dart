part of 'package:facility_management/src/ui/facility_task_detail_page.dart';

extension _TimelineSection on _FacilityTaskDetailPageState {
  // ---------------------------------------------------------
  // 8. Task Activity & Audit Timeline
  // ---------------------------------------------------------
  Widget _buildTimelineSection(CleaningTask task, ThemeData theme) {
    final status = task.taskStatus;

    final events = <_TimelineEvent>[];

    // 1. Created
    if (task.createdDate != null || task.createdBy != null) {
      events.add(
        _TimelineEvent(
          title: 'Task Created',
          time: task.createdDate.formattedFullDateTime(),
          actor: task.createdBy != null && task.createdBy!.isNotEmpty
              ? 'By ${task.createdBy}'
              : '',
          icon: Icons.add_circle_outline,
          color: Colors.blue.shade600,
        ),
      );
    }

    // 2. Scheduled
    if (task.scheduledDate != null) {
      final timeStr =
          (task.scheduledStartTime != null && task.scheduledEndTime != null)
          ? '${task.scheduledStartTime} - ${task.scheduledEndTime}'
          : task.scheduledStartTime ?? '';
      events.add(
        _TimelineEvent(
          title: 'Scheduled Time Window',
          time:
              '${task.scheduledDate.formattedFullDate()}${timeStr.isNotEmpty ? ', $timeStr' : ''}',
          actor: task.assignedUser != null && task.assignedUser!.isNotEmpty
              ? 'Assigned to ${task.assignedUser}'
              : '',
          icon: Icons.calendar_today_outlined,
          color: Colors.purple.shade600,
        ),
      );
    }

    // 3. Started
    if (task.startedAt != null) {
      events.add(
        _TimelineEvent(
          title: 'Cleaning Started',
          time: task.startedAt.formattedFullDateTime(),
          actor: task.startedBy != null && task.startedBy!.isNotEmpty
              ? 'By ${task.startedBy}'
              : '',
          icon: Icons.play_circle_outline,
          color: const Color(0xFF2563EB),
        ),
      );
    }

    // 4. Completed / Skipped / Failed
    if (status.isCompleted && task.completedAt != null) {
      events.add(
        _TimelineEvent(
          title: 'Task Completed',
          time: task.completedAt.formattedFullDateTime(),
          actor: task.completedBy != null && task.completedBy!.isNotEmpty
              ? 'By ${task.completedBy}'
              : '',
          icon: Icons.check_circle_outline,
          color: const Color(0xFF10B981),
        ),
      );
    } else if (status.isSkipped && task.skippedAt != null) {
      events.add(
        _TimelineEvent(
          title: 'Task Skipped',
          time: task.skippedAt.formattedFullDateTime(),
          actor: task.skippedBy != null && task.skippedBy!.isNotEmpty
              ? 'By ${task.skippedBy}'
              : '',
          icon: Icons.skip_next_outlined,
          color: const Color(0xFFEA580C),
        ),
      );
    } else if (status.isFailed && task.failedAt != null) {
      events.add(
        _TimelineEvent(
          title: 'Task Failed',
          time: task.failedAt.formattedFullDateTime(),
          actor: task.failedBy != null && task.failedBy!.isNotEmpty
              ? 'By ${task.failedBy}'
              : '',
          icon: Icons.cancel_outlined,
          color: const Color(0xFFDC2626),
        ),
      );
    }

    if (events.isEmpty) return const SizedBox.shrink();

    return Material(
      color: theme.colorScheme.surface,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.04),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.timeline_rounded, size: 22),
                SizedBox(width: 8),
                Text(
                  'Task Activity Timeline',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: events.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final ev = events[index];
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: ev.color.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ev.color.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Icon(ev.icon, size: 16, color: ev.color),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ev.title,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: ev.color,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            ev.time,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (ev.actor.isNotEmpty)
                            Text(
                              ev.actor,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // 9. Bottom Action Bar
  // ---------------------------------------------------------
  Widget _buildBottomActionBar(CleaningTask task, ThemeData theme) {
    final prov = context.read<FacilityProvider>();
    final isPending = task.taskStatus.isPending;
    final isInProgress = task.taskStatus.isInProgress;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            if (isPending) ...[
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size.zero,
                    foregroundColor: const Color(0xFFEA580C),
                    side: const BorderSide(color: Color(0xFFFDBA74)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    final result = await showDialog<bool>(
                      context: context,
                      builder: (_) => SkipCleaningTaskDialog(
                        taskId: task.id ?? widget.taskId,
                        taskName: task.scheduleName ?? '',
                        onConfirm: (reason) async {
                          await reportTaskResult(
                            context,
                            prov,
                            prov.skipCleaningTask(
                              taskId: task.id ?? widget.taskId,
                              remarks: reason,
                            ),
                          );
                        },
                      ),
                    );
                    if (result == true && mounted) {
                      unawaited(_loadTaskDetails());
                    }
                  },
                  child: const Text(
                    'Skip Task',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: Size.zero,
                    backgroundColor: theme.colorScheme.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text(
                    'Start Task',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: () async {
                    await reportTaskResult(
                      context,
                      prov,
                      prov.startCleaningTask(task.id ?? widget.taskId),
                    );
                    unawaited(_loadTaskDetails());
                  },
                ),
              ),
            ] else if (isInProgress) ...[
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size.zero,
                    foregroundColor: const Color(0xFFDC2626),
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    final result = await showDialog<bool>(
                      context: context,
                      builder: (_) => FailCleaningTaskDialog(
                        taskId: task.id ?? widget.taskId,
                        taskName: task.scheduleName ?? '',
                        onConfirm: (reason) async {
                          await reportTaskResult(
                            context,
                            prov,
                            prov.failCleaningTask(
                              taskId: task.id ?? widget.taskId,
                              remarks: reason,
                            ),
                          );
                        },
                      ),
                    );
                    if (result == true && mounted) {
                      unawaited(_loadTaskDetails());
                    }
                  },
                  child: const Text(
                    'Report Fail',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: Size.zero,
                    backgroundColor: const Color(0xFF10B981),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: const Text(
                    'Complete Task',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: _isSubmitting
                      ? null
                      : () => _handleCompleteTask(task),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
