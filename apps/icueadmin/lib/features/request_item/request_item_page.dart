import 'dart:async';

import 'package:auth/auth.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:icueadmin/features/request_item/models/request_item_line.dart';
import 'package:icueadmin/features/request_item/request_review_page.dart';
import 'package:icueadmin/features/request_item/widgets/request_bottom_bar.dart';
import 'package:icueadmin/features/request_item/widgets/request_item_card.dart';
import 'package:icueadmin/features/request_item/widgets/request_search_bar.dart';
import 'package:icueadmin/features/request_item/widgets/request_summary_panel.dart';
import 'package:icueadmin/features/request_item/widgets/request_variant_dialog.dart';
import 'package:icueadmin/features/request_item/widgets/requested_items_view.dart';
import 'package:icueadmin/features/request_item/widgets/to_approve_view.dart';
import 'package:inventory/inventory.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Lists every inventory item (across all stores) so staff/admins can pick items
/// and raise requests, and review previously submitted requests.
class RequestItemPage extends StatefulWidget {
  const RequestItemPage({super.key});

  @override
  State<RequestItemPage> createState() => _RequestItemPageState();
}

class _RequestItemPageState extends State<RequestItemPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchController = TextEditingController();
  final _purposeController = TextEditingController();
  final _lines = <RequestItemLine>[];
  var _isSubmitting = false;

  /// Items whose options are being read, so a second tap does not add twice.
  final _adding = <String>{};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final inventory = context.read<InventoryProvider>();
      if (inventory.stores.isEmpty) inventory.loadMasters();
      inventory.loadItems(search: '', clearCategory: true, clearStore: true);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _purposeController.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  void _onSearchChanged(String query) {
    setState(() {});
    context.read<InventoryProvider>().loadItems(
      search: query.trim(),
      clearCategory: true,
      clearStore: true,
    );
  }

  Future<void> _add(InventoryItem item) async {
    if (!_adding.add(item.id)) return;
    try {
      final variants = (await context.read<InventoryProvider>().variants(
        item.id,
      )).where((variant) => variant.active).toList();
      if (!mounted) return;

      InventoryVariant? chosenVariant;
      if (variants.length == 1) {
        chosenVariant = variants.first;
      } else if (variants.length > 1) {
        chosenVariant = await RequestVariantDialog.show(
          context,
          item: item,
          variants: variants,
        );
        if (chosenVariant == null || !mounted) return;
      }

      final key = '${item.id}|${chosenVariant?.id}';
      final existingIndex = _lines.indexWhere((line) => line.key == key);
      setState(() {
        if (existingIndex >= 0) {
          _lines[existingIndex].increment();
        } else {
          _lines.add(RequestItemLine(item: item, variant: chosenVariant));
        }
      });
    } finally {
      _adding.remove(item.id);
    }
  }

  void _removeLine(RequestItemLine line) {
    setState(() {
      _lines.remove(line);
      line.disposeLater();
    });
  }

  void _clearAllLines() {
    setState(() {
      for (final line in _lines) {
        line.disposeLater();
      }
      _lines.clear();
    });
  }

  Future<bool> _submit() async {
    if (_lines.isEmpty) {
      showMessage(context, 'Select at least one item');
      return false;
    }
    if (_purposeController.text.trim().isEmpty) {
      showMessage(context, 'Enter the purpose of the request');
      return false;
    }
    for (final line in _lines) {
      if (line.quantity <= 0) {
        showMessage(context, 'Enter a valid quantity for ${line.item.name}');
        return false;
      }
    }

    final stockProvider = context.read<StockProvider>();
    final requesterName = context.read<AuthProvider>().user?.name;
    setState(() => _isSubmitting = true);

    // One request per store and top-level category: each category has its own approvers.
    final byStoreAndCategory = <(String, String), List<RequestItemLine>>{};
    for (final line in _lines) {
      byStoreAndCategory
          .putIfAbsent((line.item.storeId, line.item.categoryId), () => [])
          .add(line);
    }

    final numbers = <String>[];
    for (final MapEntry(key: (storeId, categoryId), value: storeLines)
        in byStoreAndCategory.entries) {
      final result = await stockProvider.act('inventory-issueRequest-submit', {
        'storeId': storeId,
        'categoryId': categoryId,
        'purpose': _purposeController.text.trim(),
        'requesterName': ?requesterName,
        'lineItems': [
          for (final line in storeLines)
            {
              'itemId': line.item.id,
              'variantId': ?line.variant?.id,
              'quantity': line.quantity,
            },
        ],
      });

      if (!mounted) return false;
      if (result == null) {
        setState(() => _isSubmitting = false);
        IcueToast.error(
          context,
          stockProvider.errorMessage ?? 'Could not raise the request',
        );
        return false;
      }
      numbers.add(result['number'] as String);
      setState(() {
        for (final line in storeLines) {
          line.disposeLater();
        }
        _lines.removeWhere(storeLines.contains);
      });
    }

    if (!mounted) return false;
    setState(() => _isSubmitting = false);
    _purposeController.clear();
    showMessage(context, 'Request raised · ${numbers.join(', ')}');
    unawaited(stockProvider.myRequests.load());
    _tabController.animateTo(1);
    return true;
  }

  void _openReview() {
    final inventory = context.read<InventoryProvider>();
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => RequestReviewPage(
              lines: _lines,
              purposeController: _purposeController,
              storeName: (id) => inventory.storeName(id) ?? '',
              isSubmitting: () => _isSubmitting,
              onSubmit: _submit,
              onRemoveLine: _removeLine,
              onClearAll: _clearAllLines,
            ),
          ),
        )
        // Quantities typed or removed there show on the catalog again.
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  @override
  Widget build(BuildContext context) {
    final isWide = context.isWide;
    final inventory = context.watch<InventoryProvider>();
    final roleIds = context.watch<AuthProvider>().roleIds;
    final items = inventory.items
        .where(
          (item) =>
              item.active &&
              (inventory.category(item.categoryId)?.canRequest(roleIds) ??
                  false),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Request Items'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white.withValues(alpha: 0.7),
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          tabs: const [
            Tab(
              icon: Icon(Icons.storefront_outlined, size: 20),
              text: 'All items',
            ),
            Tab(
              icon: Icon(Icons.receipt_long_outlined, size: 20),
              text: 'My requests',
            ),
            Tab(
              icon: Icon(Icons.fact_check_outlined, size: 20),
              text: 'To approve',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          IcueCenteredBody(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Catalog Column
                        Expanded(
                          flex: 6,
                          child: _buildCatalog(context, inventory, items),
                        ),
                        const SizedBox(width: 20),
                        // Summary Column
                        SizedBox(
                          width: 380,
                          child: RequestSummaryPanel(
                            lines: _lines,
                            purposeController: _purposeController,
                            isSubmitting: _isSubmitting,
                            onSubmit: _submit,
                            onRemoveLine: _removeLine,
                            onClearAll: _clearAllLines,
                            storeName: (id) => inventory.storeName(id) ?? '',
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(
                          child: _buildCatalog(context, inventory, items),
                        ),
                        if (_lines.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          RequestBottomBar(
                            itemCount: _lines.length,
                            onReview: _openReview,
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          IcueCenteredBody(
            child: RequestedItemsView(
              onRequestNew: () => _tabController.animateTo(0),
            ),
          ),
          const IcueCenteredBody(child: ToApproveView()),
        ],
      ),
    );
  }

  Widget _buildCatalog(
    BuildContext context,
    InventoryProvider inventory,
    List<InventoryItem> items,
  ) {
    final query = _searchController.text.trim().toLowerCase();
    final visibleItems = query.isEmpty
        ? items
        : items.where((item) {
            final name = item.name.toLowerCase();
            final cat =
                inventory.category(item.categoryId)?.name.toLowerCase() ?? '';
            return name.contains(query) || cat.contains(query);
          }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RequestSearchBar(
          controller: _searchController,
          onSearchChanged: _onSearchChanged,
        ),
        const SizedBox(height: 14),
        Expanded(
          child: inventory.itemsLoading && visibleItems.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : visibleItems.isEmpty
              ? IcueEmptyState.noResults(
                  title: 'No items match your search',
                  message: 'Try searching with a different item name.',
                  onAction: () {
                    _searchController.clear();
                    _onSearchChanged('');
                  },
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final isMultiColumn = constraints.maxWidth >= 600;
                    if (isMultiColumn) {
                      final columnWidth = (constraints.maxWidth - 12) / 2;
                      return ListView(
                        children: [
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              for (final item in visibleItems)
                                SizedBox(
                                  width: columnWidth,
                                  child: _buildItemCard(item, inventory),
                                ),
                            ],
                          ),
                          if (inventory.hasMoreItems) _buildLoadMore(inventory),
                        ],
                      );
                    }
                    return ListView.separated(
                      itemCount:
                          visibleItems.length +
                          (inventory.hasMoreItems ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        if (index == visibleItems.length) {
                          return _buildLoadMore(inventory);
                        }
                        return _buildItemCard(visibleItems[index], inventory);
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildLoadMore(InventoryProvider inventory) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: IcueButton(
          label: 'Load more items',
          leadingIcon: Icons.expand_more_rounded,
          variant: IcueButtonVariant.outline,
          onPressed: () => inventory.loadItems(more: true),
        ),
      ),
    );
  }

  Widget _buildItemCard(InventoryItem item, InventoryProvider inventory) =>
      RequestItemCard(
        key: ValueKey(item.id),
        item: item,
        storeName: inventory.storeName(item.storeId) ?? '',
        categoryName: inventory.category(item.categoryId)?.name ?? '',
        lines: _lines.where((line) => line.item.id == item.id).toList(),
        onAdd: () => _add(item),
        onRemoveLine: _removeLine,
      );
}
