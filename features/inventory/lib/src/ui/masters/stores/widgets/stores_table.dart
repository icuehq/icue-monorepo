import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/masters/stores/widgets/store_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Wide-screen stores list: an [IcueClientTable] over the loaded stores.
class StoresTable extends StatelessWidget {
  const StoresTable({
    required this.stores,
    required this.managerNames,
    required this.canEdit,
    required this.onToggleActive,
    super.key,
  });

  final List<InventoryStore> stores;
  final Map<String, String> managerNames;
  final bool canEdit;
  final void Function(InventoryStore store) onToggleActive;

  @override
  Widget build(BuildContext context) {
    return IcueClientTable<InventoryStore>(
      title: 'Stores',
      items: stores,
      rowKey: (store) => store.id,
      rowLabel: (store) => store.name,
      searchHint: 'Search name, manager, location or description...',
      searchText: (store) =>
          '${store.name} ${managerNames[store.managerId] ?? ''} ${store.location ?? ''} ${store.description ?? ''}',
      onRowTap: canEdit
          ? (store) => StoreDialog.show(context, store: store)
          : null,
      primaryAction: canEdit
          ? IcueTableAction(
              label: 'Store',
              icon: Icons.add_rounded,
              onPressed: () => StoreDialog.show(context),
            )
          : null,
      emptyTitle: 'No stores yet',
      emptyMessage: 'Create stores to organize and track physical inventory across the branch.',
      emptyAction: canEdit
          ? IcueTableAction(
              label: 'Add store',
              icon: Icons.add_rounded,
              onPressed: () => StoreDialog.show(context),
            )
          : null,
      filters: [
        IcueClientFilter<InventoryStore>(
          id: 'status',
          label: 'Status',
          options: const [
            IcueTableFilterOption('active', 'Active'),
            IcueTableFilterOption('inactive', 'Inactive'),
          ],
          matches: (store, optionId) => (optionId == 'active') == store.active,
        ),
      ],
      rowActions: (store) => canEdit
          ? [
              IcueTableRowAction(
                label: 'Edit',
                icon: Icons.edit_outlined,
                inline: true,
                onPressed: (row) => StoreDialog.show(context, store: row),
              ),
              IcueTableRowAction(
                label: store.active ? 'Deactivate' : 'Activate',
                icon: store.active
                    ? Icons.block_outlined
                    : Icons.check_circle_outline_rounded,
                inline: true,
                onPressed: onToggleActive,
              ),
            ]
          : const [],
      columns: [
        IcueTableColumn(
          id: 'name',
          label: 'Store',
          flex: 3,
          minWidth: 200,
          sortable: true,
          comparator: (store) => store.name.toLowerCase(),
          hideable: false,
          cellBuilder: (context, store) => IcueTableCellText(
            store.name,
            leading: store.active ? null : const IcueInactiveBadge(),
          ),
        ),
        IcueTableColumn(
          id: 'manager',
          label: 'Manager',
          flex: 2,
          cellBuilder: (context, store) => IcueTableCellText(
            managerNames[store.managerId] ?? '—',
            style: IcueTableStyle.of(context).secondary,
          ),
        ),
        IcueTableColumn(
          id: 'location',
          label: 'Location',
          flex: 2,
          cellBuilder: (context, store) => IcueTableCellText(
            store.location ?? '—',
            style: IcueTableStyle.of(context).secondary,
          ),
        ),
        IcueTableColumn(
          id: 'description',
          label: 'Description',
          flex: 3,
          hideBelowWidth: 900,
          cellBuilder: (context, store) => IcueTableCellText(
            store.description ?? '—',
            style: IcueTableStyle.of(context).secondary,
          ),
        ),
      ],
    );
  }
}
