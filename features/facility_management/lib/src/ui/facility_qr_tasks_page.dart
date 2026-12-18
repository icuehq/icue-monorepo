import 'package:facility_management/src/models/facility_task.dart';
import 'package:facility_management/src/models/facility_task_status.dart';
import 'package:facility_management/src/providers/facility_provider.dart';
import 'package:facility_management/src/ui/facility_routes.dart';
import 'package:facility_management/src/ui/widgets/facility_task_card.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FacilityQrTasksPage extends StatefulWidget {
  const FacilityQrTasksPage({super.key, required this.qrCode});

  final String qrCode;

  @override
  State<FacilityQrTasksPage> createState() => _FacilityQrTasksPageState();
}

class _FacilityQrTasksPageState extends State<FacilityQrTasksPage> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _statusScrollController = ScrollController();
  String _selectedStatusFilter = 'All';

  final List<String> _statusFilters = [
    'All',
    'Pending',
    'InProgress',
    'Completed',
    'Skipped',
    'Failed',
  ];

  final Map<String, GlobalKey> _statusKeys = {
    for (final status in [
      'All',
      'Pending',
      'InProgress',
      'Completed',
      'Skipped',
      'Failed',
    ])
      status: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _loadQrTasks();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _statusScrollController.dispose();
    super.dispose();
  }

  void _loadQrTasks() {
    final prov = context.read<FacilityProvider>();
    prov.getCleaningTasksByQR(
      DateTime.now(),
      widget.qrCode,
      isBasicFacilityMgmt: false,
    );
  }

  void _openCameraScanner() {
    context.pushReplacement(FacilityRoutes.scanner);
  }

  void _selectStatusFilter(String status) {
    setState(() {
      _selectedStatusFilter = status;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final keyContext = _statusKeys[status]?.currentContext;
      if (keyContext != null && mounted) {
        Scrollable.ensureVisible(
          keyContext,
          alignment: 0.5,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedStatusFilter = 'All';
    });
  }

  List<FacilityTask> _filterTasks(List<FacilityTask> allTasks) {
    var filtered = allTasks;

    // Filter by status
    if (_selectedStatusFilter != 'All') {
      final targetStatus = FacilityTaskStatus.fromString(_selectedStatusFilter);
      filtered = filtered.where((t) => t.taskStatus == targetStatus).toList();
    }

    // Filter by search query safely
    final query = _searchController.text.trim().toLowerCase();
    if (query.isNotEmpty) {
      filtered = filtered.where((t) {
        final nameMatch = t.scheduleName?.toLowerCase().contains(query);
        final userMatch = t.assignedUser?.toLowerCase().contains(query);
        final roleMatch = t.assignedRole?.toLowerCase().contains(query);
        final statusMatch = t.status.toLowerCase().contains(query);
        final idMatch = t.id?.toString().contains(query);
        return (nameMatch ?? false) ||
            (userMatch ?? false) ||
            (roleMatch ?? false) ||
            statusMatch ||
            (idMatch ?? false);
      }).toList();
    }

    return filtered;
  }

  int _getStatusCount(List<FacilityTask> allTasks, String status) {
    if (status == 'All') return allTasks.length;
    final targetStatus = FacilityTaskStatus.fromString(status);
    return allTasks.where((t) => t.taskStatus == targetStatus).length;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prov = context.watch<FacilityProvider>();
    final allTasks = prov.cleaningTasksQr;
    final displayTasks = _filterTasks(allTasks);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Facility Area Tasks',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Scan Another Facility',
            onPressed: _openCameraScanner,
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Header Card (No QR ID displayed)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: _buildHeaderCard(theme, allTasks),
          ),

          // 2. Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search tasks, schedules, assigned user...',
                  hintStyle: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade500,
                  ),
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: theme.colorScheme.primary),
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  filled: true,
                  fillColor: theme.colorScheme.surface,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),

          // 3. Status Filter Tabs with Smooth Auto-Centering
          SingleChildScrollView(
            controller: _statusScrollController,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: _statusFilters.map((status) {
                final isSelected = _selectedStatusFilter == status;
                final count = _getStatusCount(allTasks, status);
                final label = status == 'InProgress' ? 'In Progress' : status;
                final color = status == 'All'
                    ? theme.colorScheme.primary
                    : FacilityTaskStatus.fromString(status).color;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    key: _statusKeys[status],
                    label: Text(
                      '$label ($count)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.w500,
                        color: isSelected ? Colors.white : Colors.grey.shade800,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: color,
                    backgroundColor: theme.colorScheme.surface,
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: isSelected ? color : Colors.grey.shade300,
                      ),
                    ),
                    onSelected: (val) {
                      _selectStatusFilter(status);
                    },
                  ),
                );
              }).toList(),
            ),
          ),

          const Divider(height: 1),

          // 4. Tasks List & Empty / Loading States
          Expanded(
            child: prov.loading && allTasks.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: () async => _loadQrTasks(),
                    child: displayTasks.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 40),
                              Center(
                                child: Container(
                                  padding: const EdgeInsets.all(24),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.surface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Colors.grey.shade200,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme.primary
                                              .withValues(alpha: 0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          allTasks.isEmpty
                                              ? Icons.cleaning_services_outlined
                                              : Icons.search_off_rounded,
                                          size: 48,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        allTasks.isEmpty
                                            ? 'No cleaning tasks found'
                                            : 'No matching tasks',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        allTasks.isEmpty
                                            ? 'There are no cleaning tasks scheduled for this facility area today.'
                                            : 'Try searching with a different keyword or resetting your filters.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                      if (allTasks.isEmpty)
                                        FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                            minimumSize: Size.zero,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 20,
                                              vertical: 12,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.qr_code_scanner,
                                            size: 18,
                                          ),
                                          label: const Text(
                                            'Scan Another Facility',
                                          ),
                                          onPressed: _openCameraScanner,
                                        )
                                      else
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: Size.zero,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 18,
                                              vertical: 10,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.filter_alt_off_outlined,
                                            size: 16,
                                          ),
                                          label: const Text('Reset Filters'),
                                          onPressed: _clearFilters,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                            itemCount: displayTasks.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final task = displayTasks[index];
                              return FacilityTaskCard(
                                task: task,
                                onChanged: _loadQrTasks,
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard(ThemeData theme, List<FacilityTask> tasks) {
    final completedCount = tasks.where((t) => t.taskStatus.isCompleted).length;
    final totalCount = tasks.length;

    return Material(
      color: theme.colorScheme.surface,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.04),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.primary.withValues(alpha: 0.15),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.apartment_rounded,
                color: theme.colorScheme.primary,
                size: 26,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Scanned Facility Area',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  if (totalCount > 0)
                    Text(
                      '$completedCount of $totalCount completed today',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: completedCount == totalCount
                            ? const Color(0xFF10B981)
                            : Colors.grey.shade600,
                      ),
                    )
                  else
                    Text(
                      'No scheduled tasks for this area',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                ],
              ),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.qr_code_scanner, size: 14),
              label: const Text('Rescan', style: TextStyle(fontSize: 11)),
              onPressed: _openCameraScanner,
            ),
          ],
        ),
      ),
    );
  }
}
