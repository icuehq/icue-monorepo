import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/masters/delete_master.dart';
import 'package:inventory/src/ui/masters/units/widgets/unit_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Wide-screen units list: an [IcueClientTable] over the loaded units.
class UnitsTable extends StatelessWidget {
  const UnitsTable({required this.units, required this.canEdit, super.key});

  final List<InventoryUnit> units;
  final bool canEdit;

  @override
  Widget build(BuildContext context) => IcueClientTable<InventoryUnit>(
    title: 'Units of measurement',
    items: units,
    rowKey: (unit) => unit.id,
    rowLabel: (unit) => unit.name,
    searchHint: 'Search name or store...',
    searchText: (unit) =>
        '${unit.name} ${context.read<InventoryProvider>().storeName(unit.storeId) ?? ''}',
    initialPageSize: 25,
    primaryAction: canEdit
        ? IcueTableAction(
            label: 'Unit',
            icon: Icons.add_rounded,
            onPressed: () => UnitDialog.show(context),
          )
        : null,
    rowActions: (unit) => canEdit
        ? [
            IcueTableRowAction(
              label: 'Delete',
              icon: Icons.delete_outline_rounded,
              inline: true,
              destructive: true,
              onPressed: (row) => confirmDeleteUnit(context, row),
            ),
          ]
        : const [],
    columns: [
      IcueTableColumn(
        id: 'name',
        label: 'Unit',
        flex: 3,
        minWidth: 200,
        sortable: true,
        comparator: (unit) => unit.name.toLowerCase(),
        hideable: false,
        cellBuilder: (context, unit) => IcueTableCellText(unit.name),
      ),
      IcueTableColumn(
        id: 'store',
        label: 'Store',
        flex: 2,
        cellBuilder: (context, unit) => IcueTableCellText(
          context.read<InventoryProvider>().storeName(unit.storeId) ?? '—',
          style: IcueTableStyle.of(context).secondary,
        ),
      ),
    ],
  );
}
