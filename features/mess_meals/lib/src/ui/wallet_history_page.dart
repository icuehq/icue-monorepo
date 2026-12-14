import 'package:auth/auth.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/models/wallet.dart';
import 'package:mess_meals/src/providers/meals_provider.dart';
import 'package:mess_meals/src/ui/widgets/wallet_recharge_card.dart';
import 'package:parent_l10n/parent_l10n.dart';
import 'package:provider/provider.dart';

/// Past wallet top-ups of the student, filtered by period and status,
/// loaded page by page while scrolling.
class WalletHistoryPage extends StatefulWidget {
  const WalletHistoryPage({super.key});

  @override
  State<WalletHistoryPage> createState() => _WalletHistoryPageState();
}

class _WalletHistoryPageState extends State<WalletHistoryPage> {
  final _scroll = ScrollController();
  RechargeFilter _filter = RechargeFilter.month(DateTime.now());
  List<WalletRecharge> _items = <WalletRecharge>[];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;

  /// Bumped on every new filter so late answers of the old one are dropped.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
        _loadMore();
      }
    });
    _loadMore();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _apply(RechargeFilter filter) {
    setState(() {
      _filter = filter;
      _items = <WalletRecharge>[];
      _page = 0;
      _hasMore = true;
      _loading = false;
      _generation++;
    });
    return _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    _loading = true;
    final generation = _generation;
    final page = await context.read<MealsProvider>().getWalletRecharges(
      _filter,
      page: _page + 1,
    );
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      _page++;
      _items = [..._items, ...?page?.items];
      _hasMore = page?.hasMore ?? false;
    });
  }

  Future<void> _pickPeriod() async {
    final current = _filter.period;
    final period = await IcueDateFilterModal.show(
      context,
      initialMode: current.mode,
      initialDate: current.date,
      initialMonth: current.month,
      initialYear: current.year,
      initialRange: current.range,
    );
    if (period == null || !mounted) return;
    await _apply(RechargeFilter(period: period, status: _filter.status));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.primary,
      appBar: AppBar(
        title: Text(l10n.rechargeHistory),
        bottom: IcueContextBar(
          label: context.watch<ParentAuthProvider>().selectedStudent?.name,
        ),
      ),
      body: IcueSheetBody(
        // One scroll view, so the filters give up their height in landscape.
        child: RefreshIndicator(
          onRefresh: () => _apply(_filter),
          child: IcueCenteredBody(
            maxWidth: IcueBreakpoints.formMaxWidth,
            child: ListView.separated(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              // Filters, rows, then a spinner or the empty state.
              itemCount: _items.length + (_hasMore || _items.isEmpty ? 2 : 1),
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                if (index == 0) return _filters(l10n);
                if (index <= _items.length) {
                  return WalletRechargeCard(recharge: _items[index - 1]);
                }
                return _hasMore
                    ? const Center(child: CircularProgressIndicator())
                    : IcueEmptyState(
                        icon: Icons.inbox_outlined,
                        title: l10n.noHistoryFound,
                        neutral: true,
                      );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _filters(ParentLocalizations l10n) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      ActionChip(
        avatar: const Icon(Icons.date_range, size: 18),
        label: Text(_filter.period.displayLabel),
        onPressed: _pickPeriod,
      ),
      // Wrapped in a record: a plain null ("All") would read as dismissed.
      PopupMenuButton<(RechargeStatus?,)>(
        initialValue: (_filter.status,),
        position: PopupMenuPosition.under,
        onSelected: (choice) =>
            _apply(RechargeFilter(period: _filter.period, status: choice.$1)),
        itemBuilder: (_) => [
          for (final status in [null, ...RechargeStatus.values])
            PopupMenuItem(
              value: (status,),
              child: Text(status?.label ?? l10n.allStatuses),
            ),
        ],
        child: Chip(
          avatar: const Icon(Icons.filter_list, size: 18),
          label: Text(_filter.status?.label ?? l10n.allStatuses),
        ),
      ),
    ],
  );
}
