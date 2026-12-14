import 'package:auth/auth.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/models/wallet.dart';
import 'package:mess_meals/src/providers/meals_provider.dart';
import 'package:mess_meals/src/ui/widgets/wallet_recharge_card.dart';
import 'package:parent_l10n/parent_l10n.dart';
import 'package:provider/provider.dart';

/// Past wallet top-ups of the student, filtered by period, status and
/// reference ID, loaded page by page while scrolling.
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
    await _apply(
      RechargeFilter(
        period: period,
        status: _filter.status,
        referenceId: _filter.referenceId,
      ),
    );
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
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.date_range, size: 18),
                    label: Text(_filter.period.displayLabel),
                    onPressed: _pickPeriod,
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final status in [null, ...RechargeStatus.values])
                        ChoiceChip(
                          label: Text(status?.label ?? l10n.allStatuses),
                          selected: _filter.status == status,
                          onSelected: (_) => _apply(
                            RechargeFilter(
                              period: _filter.period,
                              status: status,
                              referenceId: _filter.referenceId,
                            ),
                          ),
                        ),
                    ],
                  ),
                  IcueTextField(
                    hintText: l10n.referenceId,
                    icon: Icons.search,
                    textInputAction: TextInputAction.search,
                    onFieldSubmitted: (value) => _apply(
                      RechargeFilter(
                        period: _filter.period,
                        status: _filter.status,
                        referenceId: value.trim(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _apply(_filter),
                child: _items.isEmpty
                    ? _hasMore
                          ? const Center(child: CircularProgressIndicator())
                          : ListView(
                              children: [
                                IcueEmptyState(
                                  icon: Icons.inbox_outlined,
                                  title: l10n.noHistoryFound,
                                  neutral: true,
                                ),
                              ],
                            )
                    : ListView.separated(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        itemCount: _items.length + (_hasMore ? 1 : 0),
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, index) => index == _items.length
                            ? const Center(child: CircularProgressIndicator())
                            : WalletRechargeCard(recharge: _items[index]),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
