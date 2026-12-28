import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/stock/receive/widgets/receive_bar.dart';
import 'package:inventory/src/ui/stock/shared/item_picker.dart';
import 'package:inventory/src/ui/stock/shared/line_editor.dart';
import 'package:inventory/src/ui/stock/shared/stock_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Adds stock to a store. Purchases are received on their
/// purchase order.
class ReceivePage extends StatefulWidget {
  const ReceivePage({this.storeId, this.itemId, super.key});

  final String? storeId;

  /// Starts the receipt with this item ("Add stock" on an item).
  final String? itemId;

  @override
  State<ReceivePage> createState() => _ReceivePageState();
}

class _ReceivePageState extends State<ReceivePage> {
  final _form = GlobalKey<FormState>();
  final _lines = <LineDraft>[];
  final _requestId = newRequestId();
  late String? _store = widget.storeId;
  var _storeResets = 0;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    ensureMasters(context);
    if (widget.itemId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _addStartingItem());
    }
  }

  Future<void> _addStartingItem() async {
    final item = await context.read<InventoryProvider>().item(widget.itemId!);
    if (item == null || !item.active || !mounted) return;
    final picked = await pickVariant(context, item);
    if (picked == null || !mounted) return;
    setState(() {
      _store = item.storeId;
      _lines.add(LineDraft(picked.item, picked.variant)..prefillCost());
    });
  }

  @override
  void dispose() {
    for (final lineDraft in _lines) {
      lineDraft.dispose();
    }
    super.dispose();
  }

  /// Lines belong to one store's items, so a different store starts a new receipt.
  Future<void> _changeStore(String? value) async {
    if (value == _store) return;
    if (_lines.isNotEmpty) {
      final confirmed = await IcueDialog.confirm(
        context,
        title: 'Change store?',
        message: 'The items added so far belong to the current store and will be removed.',
        confirmLabel: 'Change store',
        destructive: true,
      );
      if (!confirmed || !mounted) {
        setState(() => _storeResets++);
        return;
      }
      for (final lineDraft in _lines) {
        lineDraft.dispose();
      }
      _lines.clear();
    }
    setState(() => _store = value);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_lines.isEmpty) return showMessage(context, 'Add at least one item');
    final seen = <String>{};
    for (final lineDraft in _lines) {
      final batch = lineDraft.item.tracking == Tracking.batch
          ? lineDraft.batchNumber.text.trim()
          : '';
      final key = '${lineDraft.item.id}|${lineDraft.variant?.id}|$batch';
      if (!seen.add(key)) {
        final name = lineDraft.item.name;
        return showMessage(
          context,
          batch.isEmpty
              ? '$name is added twice. Combine it into one line.'
              : '$name batch $batch is added twice. Combine it into one line.',
        );
      }
    }
    setState(() => _busy = true);
    final stockLines = [
      for (final lineDraft in _lines)
        if (lineDraft.item.tracking != Tracking.asset) lineDraft,
    ];
    final assetLines = [
      for (final lineDraft in _lines)
        if (lineDraft.item.tracking == Tracking.asset) lineDraft,
    ];
    final stockProvider = context.read<StockProvider>();
    if (stockLines.isNotEmpty) {
      final received = await stockSubmit(
        context,
        (stockProvider) => stockProvider.act('inventory-receipt-confirm', {
          'storeId': _store,
          'lineItems': [
            for (final lineDraft in stockLines)
              lineDraft.toMap(
                quantityKey: 'quantityAccepted',
                batch: true,
                receipt: true,
              ),
          ],
        }, requestId: _requestId),
        close: assetLines.isEmpty,
        done: 'Stock added',
      );
      if (!received) return _finish();
      for (final lineDraft in stockLines) {
        _lines.remove(lineDraft);
        lineDraft.dispose();
      }
    }
    for (final lineDraft in assetLines) {
      if (!await _receiveAssets(stockProvider, lineDraft)) return _finish();
      _lines.remove(lineDraft);
      lineDraft.dispose();
    }
    if (assetLines.isEmpty) return _finish();
    if (!mounted) return;
    showMessage(
      context,
      'Stock added. Register the new assets in Asset management.',
    );
    Navigator.of(context).pop();
  }

  void _finish() {
    if (mounted) setState(() => _busy = false);
  }

  /// Adds the received units as unregistered assets, to be registered in Asset management.
  Future<bool> _receiveAssets(
    StockProvider stockProvider,
    LineDraft lineDraft,
  ) async {
    final result = await stockProvider.act('inventory-asset-receive', {
      'itemId': lineDraft.item.id,
      'storeId': _store,
      'quantity': int.parse(lineDraft.quantity.text.trim()),
      'unitCost': double.tryParse(lineDraft.cost.text.trim()),
    }, requestId: lineDraft.requestId);
    if (result == null && mounted) {
      IcueToast.error(
        context,
        stockProvider.errorMessage ?? 'Could not add ${lineDraft.item.name}',
      );
    }
    return result != null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Add stock')),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: EdgeInsets.all(context.isWide ? 24 : 16),
          children: [
            IcueCenteredBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Record items that have arrived in a store. For goods ordered '
                    'on a purchase request, use "Receive items" on that request.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  IcueFormSectionCard(
                    title: '1. Choose the store',
                    icon: Icons.warehouse_outlined,
                    children: [
                      StoreDropdown(
                        // initialValue is read once; rebuild when the store is set.
                        key: ValueKey('$_store#$_storeResets'),
                        value: _store,
                        onChanged: _changeStore,
                      ),
                    ],
                  ),
                  IcueFormSectionCard(
                    title: '2. Add items and quantities',
                    icon: Icons.inventory_2_outlined,
                    children: [
                      LineEditor(
                        lineItems: _lines,
                        receipt: true,
                        storeId: _store,
                        storeRequired: true,
                        onChanged: () => setState(() {}),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: ReceiveBar(
        lines: _lines,
        busy: _busy,
        onSave: _save,
      ),
    );
  }
}
