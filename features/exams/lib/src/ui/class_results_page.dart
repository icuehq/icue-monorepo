import 'package:exams/src/models/exam_results.dart';
import 'package:exams/src/providers/exam_provider.dart';
import 'package:exams/src/ui/exam_helpers.dart';
import 'package:exams/src/ui/widgets/result_filter_sliver.dart';
import 'package:exams/src/ui/widgets/result_filter_tab.dart';
import 'package:exams/src/ui/widgets/result_search_sliver.dart';
import 'package:exams/src/ui/widgets/result_summary_sliver.dart';
import 'package:exams/src/ui/widgets/results_placeholder_sliver.dart';
import 'package:exams/src/ui/widgets/student_result_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ClassResultsPage extends StatefulWidget {
  const ClassResultsPage({
    super.key,
    required this.academicYear,
    required this.examName,
    required this.classOption,
    required this.section,
    this.initialStudentId,
    this.initialStudentName,
  });

  final String academicYear;
  final String examName;
  final ExamClassOption classOption;
  final String section;
  final int? initialStudentId;
  final String? initialStudentName;

  @override
  State<ClassResultsPage> createState() => _ClassResultsPageState();
}

class _ClassResultsPageState extends State<ClassResultsPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'ALL'; // 'ALL', 'PASSED', 'FAILED', 'NA'
  String _sortBy = 'RANK'; // 'RANK', 'PERCENTAGE', 'NAME', 'ROLL'
  int? _activeStudentFilterId;
  String? _activeStudentFilterName;
  final Set<int> _expandedStudentIds = {};

  @override
  void initState() {
    super.initState();
    _activeStudentFilterId = widget.initialStudentId;
    _activeStudentFilterName = widget.initialStudentName;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<ExamProvider>().results.isEmpty) {
        _refreshResults();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshResults() async {
    final examProvider = context.read<ExamProvider>();
    await examProvider.getExamResults(
      academicYear: widget.academicYear,
      examName: widget.examName,
      classId: widget.classOption.classId,
      section: widget.section,
    );
  }

  List<ExamResult> _getFilteredAndSortedResults(List<ExamResult> allResults) {
    var list = List<ExamResult>.from(allResults);

    // 1. Single student filter if selected from configuration
    if (_activeStudentFilterId != null) {
      list = list.where((r) => r.studentId == _activeStudentFilterId).toList();
    }

    // 2. Search query (matches Student Name, Roll No, or Admission No)
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase().trim();
      list = list.where((r) {
        final nameMatch = r.studentName.toLowerCase().contains(q);
        final rollMatch = r.rollNo?.toLowerCase().contains(q) ?? false;
        final admMatch = r.admissionNumber?.toLowerCase().contains(q) ?? false;
        return nameMatch || rollMatch || admMatch;
      }).toList();
    }

    // 3. Status filter
    switch (_statusFilter) {
      case 'PASSED':
        list = list.where((r) => r.isPassed).toList();
        break;
      case 'FAILED':
        list = list.where((r) => r.isFailed).toList();
        break;
      case 'NA':
        list = list
            .where(
              (r) =>
                  r.result?.toUpperCase() == 'N/A' ||
                  r.result?.toUpperCase() == 'NA' ||
                  r.status?.toUpperCase() == 'NA',
            )
            .toList();
        break;
      case 'ALL':
      default:
        break;
    }

    // 4. Sort
    switch (_sortBy) {
      case 'PERCENTAGE':
        list.sort((a, b) => (b.percentage ?? 0).compareTo(a.percentage ?? 0));
        break;
      case 'NAME':
        list.sort(
          (a, b) => a.studentName.toLowerCase().compareTo(
            b.studentName.toLowerCase(),
          ),
        );
        break;
      case 'ROLL':
        list.sort((a, b) => (a.rollNo ?? '').compareTo(b.rollNo ?? ''));
        break;
      case 'RANK':
      default:
        list.sort((a, b) => (a.rank ?? 9999).compareTo(b.rank ?? 9999));
        break;
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final examProvider = context.watch<ExamProvider>();
    final allResults = examProvider.results;
    final filteredResults = _getFilteredAndSortedResults(allResults);

    // KPI Metrics calculation
    final totalStudents = allResults.length;
    final passCount = allResults.where((r) => r.isPassed).length;
    final failCount = allResults.where((r) => r.isFailed).length;
    final naCount = allResults
        .where(
          (r) =>
              r.result?.toUpperCase() == 'N/A' ||
              r.result?.toUpperCase() == 'NA' ||
              r.status?.toUpperCase() == 'NA',
        )
        .length;
    final evaluatedStudents = totalStudents - naCount;
    final passPercentage = evaluatedStudents > 0
        ? ((passCount / evaluatedStudents) * 100).toStringAsFixed(1)
        : (totalStudents > 0
              ? ((passCount / totalStudents) * 100).toStringAsFixed(1)
              : '0.0');

    final validPercentages = allResults
        .where((r) => r.percentage != null)
        .map((r) => r.percentage!)
        .toList();
    final classAverage = validPercentages.isNotEmpty
        ? (validPercentages.reduce((a, b) => a + b) / validPercentages.length)
              .toStringAsFixed(1)
        : '0.0';

    ExamResult? topScorer;
    if (validPercentages.isNotEmpty) {
      final sortedList = List<ExamResult>.from(allResults)
        ..sort((a, b) => (b.percentage ?? 0).compareTo(a.percentage ?? 0));
      topScorer = sortedList.firstOrNull;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Class Results',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${widget.classOption.standard} • Section ${widget.section}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: examProvider.loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _refreshResults,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    // Context & Criteria Header Bar
                    SliverToBoxAdapter(
                      child: Container(
                        margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.school_outlined,
                              size: 18,
                              color: theme.primaryColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${widget.examName} (${widget.academicYear})',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '$totalStudents Students',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // KPI Summary Cards
                    if (allResults.isNotEmpty)
                      ResultSummarySliver(
                        passPercentage: passPercentage,
                        passCount: passCount,
                        failCount: failCount,
                        classAverage: classAverage,
                        totalStudents: totalStudents,
                        topScorer: topScorer,
                      ),

                    // Student Filter banner (if active)
                    if (_activeStudentFilterId != null)
                      ResultSearchSliver(
                        activeStudentFilterName: _activeStudentFilterName,
                        onTap: () {
                          setState(() {
                            _activeStudentFilterId = null;
                            _activeStudentFilterName = null;
                          });
                        },
                      ),

                    // Search Bar & Sort Control
                    if (allResults.isNotEmpty)
                      ResultFilterSliver(
                        searchController: _searchController,
                        searchQuery: _searchQuery,
                        sortBy: _sortBy,
                        filteredResults: filteredResults,
                        expandedStudentIds: _expandedStudentIds,
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        onQueryChanged: (val) =>
                            setState(() => _searchQuery = val),
                        onSortChanged: (val) {
                          if (val != null) {
                            setState(() => _sortBy = val);
                          }
                        },
                        onTap: () {
                          final allExpanded =
                              filteredResults.isNotEmpty &&
                              filteredResults.every(
                                (r) =>
                                    _expandedStudentIds.contains(r.studentId),
                              );
                          setState(() {
                            if (allExpanded) {
                              _expandedStudentIds.clear();
                            } else {
                              _expandedStudentIds.addAll(
                                filteredResults.map((r) => r.studentId),
                              );
                            }
                          });
                        },
                      ),

                    // Filter Segment Tabs
                    if (allResults.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: Row(
                            children: [
                              ResultFilterTab(
                                title: 'All',
                                count: allResults.length,
                                filterValue: 'ALL',
                                theme: theme,
                                statusFilter: _statusFilter,
                                selectStatusFilter: _selectStatusFilter,
                              ),
                              const SizedBox(width: 8),
                              ResultFilterTab(
                                title: 'Passed',
                                count: passCount,
                                filterValue: 'PASSED',
                                theme: theme,
                                highlightColor: const Color(0xFF10B981),
                                statusFilter: _statusFilter,
                                selectStatusFilter: _selectStatusFilter,
                              ),
                              const SizedBox(width: 8),
                              ResultFilterTab(
                                title: 'Failed',
                                count: failCount,
                                filterValue: 'FAILED',
                                theme: theme,
                                highlightColor: const Color(0xFFEF4444),
                                statusFilter: _statusFilter,
                                selectStatusFilter: _selectStatusFilter,
                              ),
                              if (naCount > 0) ...[
                                const SizedBox(width: 8),
                                ResultFilterTab(
                                  title: 'Exempted',
                                  count: naCount,
                                  filterValue: 'NA',
                                  theme: theme,
                                  highlightColor: const Color(0xFF64748B),
                                  statusFilter: _statusFilter,
                                  selectStatusFilter: _selectStatusFilter,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                    // Results List / Empty State
                    if (filteredResults.isEmpty)
                      ResultsPlaceholderSliver(
                        allResults: allResults,
                        classOption: widget.classOption,
                        section: widget.section,
                        searchQuery: _searchQuery,
                        statusFilter: _statusFilter,
                        activeStudentFilterId: _activeStudentFilterId,
                        theme: theme,
                        onPressed: () {
                          setState(() {
                            _searchQuery = '';
                            _searchController.clear();
                            _statusFilter = 'ALL';
                            _activeStudentFilterId = null;
                            _activeStudentFilterName = null;
                          });
                        },
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final result = filteredResults[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: StudentResultCard(
                                result: result,
                                isExpanded: _expandedStudentIds.contains(
                                  result.studentId,
                                ),
                                onToggleExpand: () {
                                  setState(() {
                                    if (_expandedStudentIds.contains(
                                      result.studentId,
                                    )) {
                                      _expandedStudentIds.remove(
                                        result.studentId,
                                      );
                                    } else {
                                      _expandedStudentIds.add(result.studentId);
                                    }
                                  });
                                },
                              ),
                            );
                          }, childCount: filteredResults.length),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  void _selectStatusFilter(String value) =>
      setState(() => _statusFilter = value);
}
