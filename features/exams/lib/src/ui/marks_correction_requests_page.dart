import 'package:exams/src/models/marks_correction.dart';
import 'package:exams/src/providers/exam_provider.dart';
import 'package:exams/src/ui/widgets/correction_filter_chip.dart';
import 'package:exams/src/ui/widgets/marks_correction_card.dart';
import 'package:exams/src/ui/widgets/score_change_summary.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class MarksCorrectionRequestsPage extends StatefulWidget {
  const MarksCorrectionRequestsPage({super.key});

  @override
  State<MarksCorrectionRequestsPage> createState() =>
      _MarksCorrectionRequestsPageState();
}

class _MarksCorrectionRequestsPageState
    extends State<MarksCorrectionRequestsPage> {
  CorrectionFilterStatus _selectedFilter = CorrectionFilterStatus.pending;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadRequests();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRequests() async {
    final provider = context.read<ExamProvider>();
    String? statusParam;
    switch (_selectedFilter) {
      case CorrectionFilterStatus.pending:
        statusParam = 'Pending';
        break;
      case CorrectionFilterStatus.approved:
        statusParam = 'Approved';
        break;
      case CorrectionFilterStatus.rejected:
        statusParam = 'Rejected';
        break;
    }
    await provider.getMarksCorrectionRequests(correctionStatus: statusParam);
  }

  void _onFilterChanged(CorrectionFilterStatus status) {
    if (_selectedFilter != status) {
      setState(() {
        _selectedFilter = status;
      });
      _loadRequests();
    }
  }

  List<MarksCorrectionItem> _filterItems(List<MarksCorrectionItem> items) {
    if (_searchQuery.trim().isEmpty) {
      return items;
    }
    final query = _searchQuery.trim().toLowerCase();
    return items.where((item) {
      final name = item.studentName?.toLowerCase() ?? '';
      final roll = item.rollNo?.toLowerCase() ?? '';
      final admission = item.admissionNumber?.toLowerCase() ?? '';
      final standard = item.standard?.toLowerCase() ?? '';
      final section = item.section?.toLowerCase() ?? '';
      final exam = item.examName?.toLowerCase() ?? '';
      final subject = item.subject?.toLowerCase() ?? '';
      final reason = item.correction?.reason?.toLowerCase() ?? '';
      final requester = item.correction?.requestedBy?.toLowerCase() ?? '';

      return name.contains(query) ||
          roll.contains(query) ||
          admission.contains(query) ||
          standard.contains(query) ||
          section.contains(query) ||
          exam.contains(query) ||
          subject.contains(query) ||
          reason.contains(query) ||
          requester.contains(query);
    }).toList();
  }

  Future<void> _handleApprove(MarksCorrectionItem item) async {
    final remarksController = TextEditingController(text: 'Approved');
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF059669),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Approve Request',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Are you sure you want to approve the marks correction for ${item.studentName ?? "this student"}?',
                style: const TextStyle(fontSize: 14, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 12),
              ScoreChangeSummary(item: item),
              const SizedBox(height: 16),
              const Text(
                'Approval Remarks (optional)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: remarksController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Enter any remarks or notes...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final examProvider = context.read<ExamProvider>();
      await examProvider.approveMarksCorrection(
        context: context,
        examId: item.examId,
        studentId: item.studentId,
        decision: 'Approved',
        remarks: remarksController.text.trim(),
        showLoading: false,
      );
    }
  }

  Future<void> _handleReject(MarksCorrectionItem item) async {
    final remarksController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.cancel_rounded,
                color: Color(0xFFDC2626),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Reject Request',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Are you sure you want to reject the marks correction for ${item.studentName ?? "this student"}?',
                style: const TextStyle(fontSize: 14, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 12),
              ScoreChangeSummary(item: item),
              const SizedBox(height: 16),
              const Text(
                'Rejection Reason / Remarks',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: remarksController,
                maxLines: 2,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter a rejection reason';
                  }
                  return null;
                },
                decoration: InputDecoration(
                  hintText:
                      'e.g. Marks verified with answer sheet, no error found',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final examProvider = context.read<ExamProvider>();
      await examProvider.approveMarksCorrection(
        context: context,
        examId: item.examId,
        studentId: item.studentId,
        decision: 'Rejected',
        remarks: remarksController.text.trim(),
        showLoading: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(title: const Text('Marks Correction Requests')),
      body: Column(
        children: [
          // Filter Chips and Search Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                // Status Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      CorrectionFilterChip(
                        label: 'Pending',
                        filter: CorrectionFilterStatus.pending,
                        color: const Color(0xFFF59E0B),
                        selectedFilter: _selectedFilter,
                        onFilterChanged: _onFilterChanged,
                      ),
                      const SizedBox(width: 8),
                      CorrectionFilterChip(
                        label: 'Approved',
                        filter: CorrectionFilterStatus.approved,
                        color: const Color(0xFF10B981),
                        selectedFilter: _selectedFilter,
                        onFilterChanged: _onFilterChanged,
                      ),
                      const SizedBox(width: 8),
                      CorrectionFilterChip(
                        label: 'Rejected',
                        filter: CorrectionFilterStatus.rejected,
                        color: const Color(0xFFEF4444),
                        selectedFilter: _selectedFilter,
                        onFilterChanged: _onFilterChanged,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // Search Input
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by student, roll no, exam, or subject...',
                    hintStyle: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 13,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: Color(0xFF94A3B8),
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            color: const Color(0xFF64748B),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: Color(0xFF096252),
                        width: 1.5,
                      ),
                    ),
                  ),
                  onChanged: (val) {
                    setState(() => _searchQuery = val);
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // Content List
          Expanded(
            child: Consumer<ExamProvider>(
              builder: (context, provider, _) {
                if (provider.loadingMarksCorrections) {
                  return const Center(
                    child: CircularProgressIndicator.adaptive(),
                  );
                }

                final filteredList = _filterItems(
                  provider.marksCorrectionRequests,
                );

                if (filteredList.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: _loadRequests,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.45,
                          child: IcueEmptyState(
                            icon: Icons.inbox_outlined,
                            title: _searchQuery.isNotEmpty
                                ? 'No requests match "$_searchQuery"'
                                : 'No ${_selectedFilter.name} marks correction requests found.',
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: _loadRequests,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    itemCount: filteredList.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = filteredList[index];
                      return MarksCorrectionCard(
                        item: item,
                        onApprove: () => _handleApprove(item),
                        onReject: () => _handleReject(item),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
