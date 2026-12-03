import 'package:exams/src/models/exam_results.dart';
import 'package:material_ui/material_ui.dart';

class ResultFilterSliver extends StatelessWidget {
  const ResultFilterSliver({
    super.key,
    required this.searchController,
    required this.searchQuery,
    required this.sortBy,
    required this.filteredResults,
    required this.expandedStudentIds,
    required this.onPressed,
    required this.onQueryChanged,
    required this.onSortChanged,
    required this.onTap,
  });

  final TextEditingController searchController;
  final String searchQuery;
  final String sortBy;
  final List<ExamResult> filteredResults;
  final Set<int> expandedStudentIds;
  final void Function() onPressed;
  final void Function(String) onQueryChanged;
  final void Function(String?) onSortChanged;
  final void Function() onTap;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: Row(
          children: [
            // Search TextField
            Expanded(
              child: Container(
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: TextField(
                  controller: searchController,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF0F172A),
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search student, roll or adm...',
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade400,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      size: 18,
                      color: Color(0xFF64748B),
                    ),
                    suffixIcon: searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.clear,
                              size: 16,
                              color: Color(0xFF64748B),
                            ),
                            onPressed: onPressed,
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onChanged: onQueryChanged,
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Sort Dropdown
            Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: sortBy,
                  icon: const Icon(
                    Icons.sort_rounded,
                    size: 18,
                    color: Color(0xFF64748B),
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'RANK', child: Text('Rank')),
                    DropdownMenuItem(
                      value: 'PERCENTAGE',
                      child: Text('Score %'),
                    ),
                    DropdownMenuItem(value: 'NAME', child: Text('Name')),
                    DropdownMenuItem(value: 'ROLL', child: Text('Roll No')),
                  ],
                  onChanged: onSortChanged,
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Expand / Collapse All Button
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Builder(
                  builder: (context) {
                    final allExpanded =
                        filteredResults.isNotEmpty &&
                        filteredResults.every(
                          (r) => expandedStudentIds.contains(r.studentId),
                        );
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          allExpanded ? Icons.unfold_less : Icons.unfold_more,
                          size: 18,
                          color: const Color(0xFF64748B),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          allExpanded ? 'Collapse' : 'Expand',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
