import 'package:exams/src/models/exam_results.dart';
import 'package:exams/src/ui/exam_helpers.dart';
import 'package:material_ui/material_ui.dart';

class ResultsPlaceholderSliver extends StatelessWidget {
  const ResultsPlaceholderSliver({
    super.key,
    required this.allResults,
    required this.classOption,
    required this.section,
    required this.searchQuery,
    required this.statusFilter,
    required this.activeStudentFilterId,
    required this.theme,
    required this.onPressed,
  });

  final List<ExamResult> allResults;
  final ExamClassOption classOption;
  final String section;
  final String searchQuery;
  final String statusFilter;
  final int? activeStudentFilterId;
  final ThemeData theme;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.assignment_outlined,
                size: 52,
                color: Colors.grey.shade400,
              ),
              const SizedBox(height: 14),
              Text(
                allResults.isEmpty
                    ? 'No Results Found'
                    : 'No Matching Students',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                allResults.isEmpty
                    ? 'No exam results available for ${classOption.standard} Section $section.'
                    : 'No students match your filter or search criteria.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
              if (allResults.isNotEmpty &&
                  (searchQuery.isNotEmpty ||
                      statusFilter != 'ALL' ||
                      activeStudentFilterId != null)) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(120, 36),
                    side: BorderSide(color: theme.primaryColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: onPressed,
                  child: const Text('Clear Filters'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
