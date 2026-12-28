import 'package:auth/auth.dart';
import 'package:go_router/go_router.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Pending requests the signed-in user may approve or reject (never their own).
class ToApproveView extends StatefulWidget {
  const ToApproveView({super.key});

  @override
  State<ToApproveView> createState() => _ToApproveViewState();
}

class _ToApproveViewState extends State<ToApproveView> {
  List<InventoryIssueRequest>? _pending;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final inventory = context.read<InventoryProvider>();
    final stock = context.read<StockProvider>();
    try {
      // Categories say who approves, and that can change after they were first
      // loaded, so read them again.
      await inventory.loadMasters();
      // shortcut: the newest 100 pending requests, filtered here; query by
      // approver if a branch ever has more than that waiting.
      final pending = await stock.pendingRequests(limit: 100);
      if (mounted) {
        setState(() {
          _pending = pending;
          _failed = false;
        });
      }
    } catch (error, stack) {
      logError(error, stack, 'Loading requests to approve');
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _open(InventoryIssueRequest request) async {
    await context.push('${InventoryRoutes.inventoryApproval}?id=${request.id}');
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final stock = context.watch<StockProvider>();
    final roleIds = context.watch<AuthProvider>().roleIds;

    if (_failed) {
      return Center(
        child: IcueButton(
          label: 'Could not load. Try again',
          onPressed: _load,
          variant: IcueButtonVariant.outline,
        ),
      );
    }
    final pending = _pending;
    if (pending == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final mine = [
      for (final request in pending)
        if (request.createdBy != stock.uid &&
            (inventory
                    .category(request.categoryId)
                    ?.canApprove(stock.uid, roleIds) ??
                false))
          request,
    ];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (mine.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: Text('Nothing is waiting for your approval'),
              ),
            ),
          for (final request in mine)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                onTap: () => _open(request),
                title: Text(
                  request.purpose,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  [
                    [
                      for (final line in request.lineItems)
                        '${stock.itemName(line.itemId)} × '
                            '${line.requested.toQuantityText()}',
                    ].join(', '),
                    [
                      request.number,
                      ?request.requesterName,
                      ?inventory.storeName(request.storeId),
                    ].join(' · '),
                  ].join('\n'),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
        ],
      ),
    );
  }
}
