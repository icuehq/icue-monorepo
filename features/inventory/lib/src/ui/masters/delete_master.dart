import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<void> confirmDeleteUnit(BuildContext context, InventoryUnit unit) {
  final provider = context.read<InventoryProvider>();
  return _confirmDelete(
    context,
    provider,
    kind: 'unit',
    name: unit.name,
    delete: () => provider.deleteUnit(unit),
  );
}

Future<void> confirmDeleteCategory(
  BuildContext context,
  InventoryCategory category,
) {
  final provider = context.read<InventoryProvider>();
  return _confirmDelete(
    context,
    provider,
    kind: 'category',
    name: category.name,
    delete: () => provider.deleteCategory(category),
  );
}

/// Asks, deletes, and shows why when the delete is refused.
Future<void> _confirmDelete(
  BuildContext context,
  InventoryProvider provider, {
  required String kind,
  required String name,
  required Future<bool> Function() delete,
}) async {
  final confirmed = await IcueDialog.confirm(
    context,
    title: 'Delete $kind?',
    message: '"$name" will be deleted. This cannot be undone.',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;
  final deleted = await delete();
  if (!context.mounted) return;
  if (deleted) {
    IcueToast.success(context, '"$name" deleted');
  } else {
    IcueToast.error(
      context,
      provider.errorMessage ?? 'The $kind could not be deleted',
    );
  }
}
