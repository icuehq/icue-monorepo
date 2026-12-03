import 'package:exams/src/ui/widgets/student_filter_chip.dart';
import 'package:material_ui/material_ui.dart';

class MarksEntryHeader extends StatelessWidget {
  const MarksEntryHeader({
    super.key,
    required this.theme,
    required this.total,
    required this.enteredCount,
    required this.pendingCount,
    required this.presentCount,
    required this.absentCount,
    required this.naCount,
    required this.progress,
    required this.searchController,
    required this.searchQuery,
    required this.filterStatus,
    required this.selectFilter,
    required this.onPressed,
    required this.onChanged,
  });

  final ThemeData theme;
  final int total;
  final int enteredCount;
  final int pendingCount;
  final int presentCount;
  final int absentCount;
  final int naCount;
  final double progress;
  final TextEditingController searchController;
  final String searchQuery;
  final String filterStatus;
  final void Function(String) selectFilter;
  final void Function() onPressed;
  final void Function(String) onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // KPI Progress row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '$enteredCount of $total Entered',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${(progress * 100).toInt()}% Done',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: theme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: const Color(0xFFE2E8F0),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            theme.primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Search Field
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: searchController,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search roll, student name, admission #',
                  hintStyle: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF94A3B8),
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    size: 18,
                    color: Color(0xFF64748B),
                  ),
                  suffixIcon: searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: onPressed,
                        )
                      : null,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onChanged: onChanged,
              ),
            ),
          ),

          // Status Filter Tabs (All, Pending, Present, Absent, N/A)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                StudentFilterChip(
                  filterKey: 'ALL',
                  label: 'All ($total)',
                  filterStatus: filterStatus,
                  selectFilter: selectFilter,
                ),
                StudentFilterChip(
                  filterKey: 'PENDING',
                  label: 'Pending ($pendingCount)',
                  filterStatus: filterStatus,
                  selectFilter: selectFilter,
                ),
                StudentFilterChip(
                  filterKey: 'PRESENT',
                  label: 'Present ($presentCount)',
                  filterStatus: filterStatus,
                  selectFilter: selectFilter,
                ),
                StudentFilterChip(
                  filterKey: 'ABSENT',
                  label: 'Absent ($absentCount)',
                  filterStatus: filterStatus,
                  selectFilter: selectFilter,
                ),
                if (naCount > 0)
                  StudentFilterChip(
                    filterKey: 'NA',
                    label: 'Exempted ($naCount)',
                    filterStatus: filterStatus,
                    selectFilter: selectFilter,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
