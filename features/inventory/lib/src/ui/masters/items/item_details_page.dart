import 'package:go_router/go_router.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/masters/items/widgets/item_header_card.dart';
import 'package:inventory/src/ui/masters/items/widgets/item_info_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ItemDetailsPage extends StatefulWidget {
  const ItemDetailsPage({super.key, required this.itemId});

  final String itemId;

  @override
  State<ItemDetailsPage> createState() => _ItemDetailsPageState();
}

class _ItemDetailsPageState extends State<ItemDetailsPage> {
  InventoryItem? _item;
  List<InventoryVariant> _variants = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final inventoryProvider = context.read<InventoryProvider>();
    if (inventoryProvider.categories.isEmpty) {
      await inventoryProvider.loadMasters();
    }
    final item = await inventoryProvider.item(widget.itemId);
    if (!mounted) return;
    setState(() {
      _item = item;
      _loaded = true;
    });
    if (item == null) return;
    final variants = await inventoryProvider.variants(item.id);
    await inventoryProvider.loadStockOf(item);
    if (mounted) setState(() => _variants = variants);
  }

  Future<void> _open(String route, {Object? extra}) async {
    await context.push(route, extra: extra);
    if (mounted) await _load();
  }

  Future<void> _setActive(InventoryItem item, {required bool active}) async {
    final inventoryProvider = context.read<InventoryProvider>();
    if (await inventoryProvider.setItemActive(item.id, active: active)) {
      await _load();
    } else if (mounted) {
      IcueToast.error(
        context,
        inventoryProvider.errorMessage ?? 'Could not save. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final inventoryProvider = context.watch<InventoryProvider>();
    final theme = Theme.of(context);
    final item = _item;

    if (item == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Item details')),
        body: Center(
          child: _loaded
              ? const Text('Item not found')
              : const CircularProgressIndicator(),
        ),
      );
    }

    final category = inventoryProvider.category(item.categoryId)?.name ?? '—';
    final subcategory = item.subcategoryId == null
        ? null
        : inventoryProvider.category(item.subcategoryId!)?.name;
    final store = inventoryProvider.storeName(item.storeId) ?? '—';
    final reorder = item.reorderLevel;
    final price = item.defaultPrice;
    final stock = inventoryProvider.inStock[item.id];
    final low = stock != null && reorder != null && stock <= reorder;

    final header = ItemHeaderCard(
      item: item,
      subtitle: [category, ?subcategory, store].join(' · '),
      lowStock: low,
      actions: [
        if (item.active)
          IcueButton(
            label: 'Add stock',
            onPressed: () =>
                _open('${InventoryRoutes.inventoryReceive}?item=${item.id}'),
            leadingIcon: Icons.add_box_outlined,
          ),
        IcueButton(
          label: 'Stock levels',
          onPressed: () => _open(InventoryRoutes.inventoryStock),
          variant: IcueButtonVariant.outline,
          leadingIcon: Icons.stacked_bar_chart_outlined,
        ),
        IcueButton(
          label: 'Edit',
          onPressed: () =>
              _open(InventoryRoutes.inventoryItemForm, extra: item),
          variant: IcueButtonVariant.outline,
          leadingIcon: Icons.edit_outlined,
        ),
      ],
    );

    final figures = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth >= IcueBreakpoints.table
            ? (constraints.maxWidth - 32) / 3
            : constraints.maxWidth;
        return Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            IcueKpiCard(
              width: width,
              icon: Icons.inventory_2_outlined,
              label: 'In stock',
              value: stock == null
                  ? '—'
                  : '${stock.toQuantityText()} ${item.stockUnit}',
              caption: low ? 'At or below the reorder level' : null,
              color: low ? theme.colorScheme.error : null,
            ),
            IcueKpiCard(
              width: width,
              icon: Icons.refresh_outlined,
              label: 'Reorder level',
              value: reorder == null
                  ? 'Not set'
                  : '${reorder.toQuantityText()} ${item.stockUnit}',
            ),
            IcueKpiCard(
              width: width,
              icon: Icons.payments_outlined,
              label: 'Default price',
              value: price == null ? 'Not set' : price.toRupees(),
              caption: price == null ? null : 'per ${item.stockUnit}',
            ),
          ],
        );
      },
    );

    final details = IcueFormSectionCard(
      title: 'Item details',
      icon: Icons.category_outlined,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            // Two facts per line once each still has room to read.
            final width = constraints.maxWidth >= 520
                ? (constraints.maxWidth - 16) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final row in [
                  ItemInfoRow(
                    icon: Icons.store_mall_directory_outlined,
                    label: 'Store',
                    value: store,
                  ),
                  ItemInfoRow(
                    icon: Icons.folder_outlined,
                    label: 'Category',
                    value: category,
                    helper: subcategory == null ? null : 'Sub: $subcategory',
                  ),
                  ItemInfoRow(
                    icon: Icons.straighten_outlined,
                    label: 'Stock unit',
                    value: item.stockUnit,
                  ),
                  ItemInfoRow(
                    icon: Icons.track_changes_outlined,
                    label: 'Item type',
                    value: item.tracking.label,
                    helper: switch (item.tracking) {
                      Tracking.quantity => 'Counted in bulk quantities',
                      Tracking.batch =>
                        'Tracked by batch number and expiry date',
                      Tracking.asset => 'Tracked as individual assets',
                    },
                  ),
                ])
                  SizedBox(width: width, child: row),
              ],
            );
          },
        ),
      ],
    );
    final variantList = _variants.isEmpty
        ? null
        : IcueFormSectionCard(
            title: 'Variants (${_variants.length})',
            icon: Icons.style_outlined,
            children: [
              for (final variant in _variants)
                ItemInfoRow(
                  icon: Icons.sell_outlined,
                  label: variant.sku,
                  value: variant.attrs.isEmpty
                      ? '—'
                      : variant.attrs.entries
                            .map((entry) => '${entry.key}: ${entry.value}')
                            .join(', '),
                  helper: variant.active ? null : 'Inactive',
                ),
            ],
          );
    final availability = IcueFormSectionCard(
      title: 'Availability',
      icon: Icons.toggle_on_outlined,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Active in catalog',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            item.active
                ? 'Available for purchase requests and stock issuance'
                : 'Hidden from new requests and purchases',
          ),
          value: item.active,
          onChanged: (value) => _setActive(item, active: value),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Item details')),
      body: ListView(
        padding: EdgeInsets.all(context.isWide ? 24 : 16),
        children: [
          header,
          const SizedBox(height: 16),
          figures,
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth >= IcueBreakpoints.wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Column(children: [details, ?variantList]),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: availability),
                    ],
                  )
                : Column(children: [details, ?variantList, availability]),
          ),
        ],
      ),
    );
  }
}
