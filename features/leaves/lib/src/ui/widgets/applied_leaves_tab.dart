import 'package:icue_ui/icue_ui.dart';
import 'package:leaves/src/models/leave_application.dart';
import 'package:leaves/src/providers/leave_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Color leaveStatusColor(String status) {
  switch (status.toLowerCase()) {
    case 'approved':
      return const Color(0xFF059669);
    case 'rejected':
      return const Color(0xFFDC2626);
    case 'requested':
    default:
      return const Color(0xFFD97706);
  }
}

Color leaveStatusBackground(String status) {
  switch (status.toLowerCase()) {
    case 'approved':
      return const Color(0xFFECFDF5);
    case 'rejected':
      return const Color(0xFFFEF2F2);
    case 'requested':
    default:
      return const Color(0xFFFEF3C7);
  }
}

IconData leaveStatusIcon(String status) {
  switch (status.toLowerCase()) {
    case 'approved':
      return Icons.check_circle_outline_rounded;
    case 'rejected':
      return Icons.cancel_outlined;
    case 'requested':
    default:
      return Icons.schedule_rounded;
  }
}

IconData leaveCategoryIcon(String leaveType) {
  final type = leaveType.toLowerCase();
  if (type.contains('casual') || type.contains('(cl)')) {
    return Icons.beach_access_rounded;
  } else if (type.contains('sick') || type.contains('medical')) {
    return Icons.medical_services_rounded;
  } else if (type.contains('earned') || type.contains('(el)')) {
    return Icons.verified_rounded;
  } else if (type.contains('maternity')) {
    return Icons.family_restroom_rounded;
  } else if (type.contains('paternity')) {
    return Icons.child_care_rounded;
  } else if (type.contains('bereavement')) {
    return Icons.favorite_border_rounded;
  } else if (type.contains('marriage')) {
    return Icons.celebration_rounded;
  }
  return Icons.event_note_rounded;
}

String formatLeaveDateRange(DateTime? from, DateTime? to) {
  if (from == null && to == null) return 'Dates not specified';
  if (from != null && to == null) return (from).toDisplayDate();
  if (from == null && to != null) return (to).toDisplayDate();

  final fromStr = (from!).toDisplayDate();
  final toStr = (to!).toDisplayDate();
  if (fromStr == toStr) return fromStr;
  return '$fromStr – $toStr';
}

class AppliedLeavesTab extends StatefulWidget {
  const AppliedLeavesTab({super.key, required this.status});

  final String status;

  @override
  State<AppliedLeavesTab> createState() => _AppliedLeavesTabState();
}

class _AppliedLeavesTabState extends State<AppliedLeavesTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final status = widget.status;

    return Consumer<LeaveProvider>(
      builder: (context, provider, _) {
        final list = provider.getAppliedLeaves(status);
        final isLoading = provider.isAppliedLeavesLoading(status);
        final isLoaded = provider.hasLoadedAppliedLeaves(status);
        final errorMessage = provider.getAppliedLeavesError(status);

        // If loading (or if active tab has not loaded yet), show loading spinner
        if (isLoading ||
            (!isLoaded && provider.selectedAppliedStatus == status)) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text(
                  'Loading applications...',
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              ],
            ),
          );
        }

        // If not loaded and not active (offscreen tab in TabBarView), keep blank without running spinners
        if (!isLoaded) {
          return const SizedBox.shrink();
        }

        if (errorMessage != null && list.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 56,
                    color: Color(0xFFEF4444),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    errorMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () {
                      provider.fetchAppliedLeaves(
                        status: status,
                        refresh: true,
                      );
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            await provider.fetchAppliedLeaves(status: status, refresh: true);
          },
          child: list.isEmpty
              ? SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: MediaQuery.of(context).size.height * 0.65,
                    child: Center(
                      child: IcueEmptyState(
                        icon: Icons.inbox_outlined,
                        title: 'No $status leave applications found.',
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    return _buildApplicationCard(context, list[index]);
                  },
                ),
        );
      },
    );
  }

  Widget _buildApplicationCard(
    BuildContext context,
    LeaveApplication application,
  ) {
    final statusColor = leaveStatusColor(application.status);
    final statusBgColor = leaveStatusBackground(application.status);
    final statusIcon = leaveStatusIcon(application.status);
    final categoryIcon = leaveCategoryIcon(application.leaveType);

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
            // Top Row: Category and Status Pill
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    categoryIcon,
                    size: 22,
                    color: const Color(0xFF0284C7),
                  ),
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
                              application.leaveType,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: statusBgColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(statusIcon, size: 12, color: statusColor),
                                const SizedBox(width: 4),
                                Text(
                                  application.status,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Date range row
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: Color(0xFF64748B),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            formatLeaveDateRange(
                              application.fromDate,
                              application.toDate,
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF475569),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              application.formattedDuration,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF334155),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Reason Section
            if (application.reason != null &&
                application.reason!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Reason: ',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      application.reason!.trim(),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF1E293B),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ],

            // Remarks Section (e.g. approval or rejection remarks)
            if (application.approveOrRejectionRemarks != null &&
                application.approveOrRejectionRemarks!.trim().isNotEmpty &&
                application.approveOrRejectionRemarks!.trim() != '{NULL}') ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: statusBgColor.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: statusColor.withValues(alpha: 0.2)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      application.status.toLowerCase() == 'rejected'
                          ? Icons.info_outline_rounded
                          : Icons.rate_review_outlined,
                      size: 14,
                      color: statusColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Remarks: ${application.approveOrRejectionRemarks!.trim()}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Applied On Timestamp Footer
            if (application.createdOn != null ||
                application.requestedDate != null) ...[
              const SizedBox(height: 10),
              Text(
                'Applied: ${(application.createdOn ?? application.requestedDate!).toDisplayDate()}',
                style: const TextStyle(
                  fontSize: 10,
                  color: Color(0xFF94A3B8),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
