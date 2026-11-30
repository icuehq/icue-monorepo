import 'package:auth/auth.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/masters/stores/widgets/store_card.dart';
import 'package:inventory/src/ui/masters/stores/widgets/store_dialog.dart';
import 'package:inventory/src/ui/masters/stores/widgets/stores_table.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Stores: a table on wide screens, searchable cards on phones.
class StoresPage extends StatefulWidget {
  const StoresPage({super.key});

  @override
  State<StoresPage> createState() => _StoresPageState();
}

class _StoresPageState extends State<StoresPage> {
  String _searchQuery = '';

  /// Manager display names by ID; Firestore keeps only the IDs.
  Map<String, String> _managerNames = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final inventoryProvider = context.read<InventoryProvider>();
      if (inventoryProvider.stores.isEmpty) {
        await inventoryProvider.loadMasters();
      }
    });
    _loadManagerNames();
  }

  Future<void> _loadManagerNames() async {
    try {
      final users = await context.read<AuthProvider>().usersByRole(
        RoleIds.storeManager,
      );
      if (mounted) {
        setState(
          () => _managerNames = {
            for (final user in users) '${user.id}': user.displayName,
          },
        );
      }
    } catch (error, stack) {
      logError(error, stack, 'Loading manager names');
      // The list still works without names; managers show as "—".
    }
  }

  Future<void> _toggleActive(BuildContext context, InventoryStore store) async {
    final deactivating = store.active;
    final confirmed = await IcueDialog.confirm(
      context,
      title: deactivating ? 'Deactivate store?' : 'Activate store?',
      message: deactivating
          ? '"${store.name}" will no longer be offered for new stock activity.'
          : '"${store.name}" will be available for stock activity again.',
      confirmLabel: deactivating ? 'Deactivate' : 'Activate',
      destructive: deactivating,
    );
    if (!confirmed || !context.mounted) return;
    final inventoryProvider = context.read<InventoryProvider>();
    final success = await inventoryProvider.setStoreActive(
      store.id,
      active: !store.active,
    );
    if (!success && context.mounted) {
      IcueToast.error(
        context,
        inventoryProvider.errorMessage ?? 'Failed to update store status',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final inventoryProvider = context.watch<InventoryProvider>();
    // Store managers see their stores but cannot add or change them.
    final canEdit = !context.read<AuthProvider>().isAssignedStoresOnly;
    final allStores = inventoryProvider.stores;
    final wide = context.isWide;

    final query = _searchQuery.toLowerCase();
    final filteredStores = [
      for (final store in allStores)
        if ('${store.name} ${store.location ?? ''} ${store.description ?? ''}'
            .toLowerCase()
            .contains(query))
          store,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Stores')),
      floatingActionButton: !wide && canEdit
          ? FloatingActionButton.extended(
              onPressed: () => StoreDialog.show(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add store'),
            )
          : null,
      body: inventoryProvider.isLoading && allStores.isEmpty
          ? const IcueSkeletonCardList()
          : wide
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: StoresTable(
                stores: allStores,
                managerNames: _managerNames,
                canEdit: canEdit,
                onToggleActive: (store) => _toggleActive(context, store),
              ),
            )
          : RefreshIndicator(
              onRefresh: inventoryProvider.loadMasters,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: SearchBar(
                      hintText: 'Search stores by name or location…',
                      leading: const Icon(Icons.search, size: 20),
                      elevation: const WidgetStatePropertyAll(0),
                      onChanged: (value) =>
                          setState(() => _searchQuery = value.trim()),
                    ),
                  ),
                  Expanded(
                    child: filteredStores.isEmpty
                        ? IcueEmptyState(
                            icon: allStores.isEmpty
                                ? Icons.warehouse_outlined
                                : Icons.search_off_rounded,
                            title: allStores.isEmpty
                                ? 'No stores yet'
                                : 'No matching stores',
                            message: allStores.isEmpty
                                ? 'Create stores to organize and track physical inventory across the branch.'
                                : 'Try a different search.',
                            neutral: allStores.isNotEmpty,
                          )
                        : IcueAdaptiveCardList(
                            padding: const EdgeInsets.all(12),
                            spacing: 8,
                            itemCount: filteredStores.length,
                            itemBuilder: (context, index) => StoreCard(
                              store: filteredStores[index],
                              managerName:
                                  _managerNames[filteredStores[index]
                                      .managerId],
                              canEdit: canEdit,
                              onEdit: (store) =>
                                  StoreDialog.show(context, store: store),
                              onToggleActive: (store) =>
                                  _toggleActive(context, store),
                            ),
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}
