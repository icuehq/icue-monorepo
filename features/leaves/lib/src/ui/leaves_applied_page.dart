import 'package:leaves/src/providers/leave_provider.dart';
import 'package:leaves/src/ui/widgets/applied_leaves_tab.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class LeavesAppliedPage extends StatefulWidget {
  const LeavesAppliedPage({super.key, this.initialStatus});

  final String? initialStatus;

  @override
  State<LeavesAppliedPage> createState() => _LeavesAppliedPageState();
}

class _LeavesAppliedPageState extends State<LeavesAppliedPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final List<String> _statuses = const ['Requested', 'Approved', 'Rejected'];

  @override
  void initState() {
    super.initState();
    final initialIndex = widget.initialStatus != null
        ? _statuses.indexOf(widget.initialStatus!)
        : 0;
    _tabController = TabController(
      length: _statuses.length,
      vsync: this,
      initialIndex: initialIndex >= 0 ? initialIndex : 0,
    );

    _tabController.addListener(_handleTabChange);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final initialStatus = _statuses[_tabController.index];
      context.read<LeaveProvider>().setAppliedStatus(initialStatus);
    });
  }

  void _handleTabChange() {
    final status = _statuses[_tabController.index];
    context.read<LeaveProvider>().setAppliedStatus(status);
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Leaves Applied'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(58),
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            height: 44,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.all(4),
            child: AnimatedBuilder(
              animation: _tabController,
              builder: (context, _) {
                final primaryColor = Theme.of(context).primaryColor;
                return TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: primaryColor,
                  unselectedLabelColor: Colors.white,
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  tabs: _statuses.map((status) {
                    return Consumer<LeaveProvider>(
                      builder: (context, provider, _) {
                        final count = provider.appliedCount(status);
                        final isSelected =
                            _statuses[_tabController.index] == status;
                        return Tab(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(status),
                              if (count > 0) ...[
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? leaveStatusBackground(status)
                                        : Colors.white.withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '$count',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? leaveStatusColor(status)
                                          : Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: _statuses.map((status) {
          return AppliedLeavesTab(key: ValueKey(status), status: status);
        }).toList(),
      ),
    );
  }
}
