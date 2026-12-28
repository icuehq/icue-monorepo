import 'package:icue_ui/icue_ui.dart';
import 'package:icueadmin/features/request_item/models/request_item_line.dart';
import 'package:icueadmin/features/request_item/widgets/request_quantity_stepper.dart';
import 'package:inventory/inventory.dart';
import 'package:material_ui/material_ui.dart';

/// One item in the catalog. The card itself is not tappable: items are added
/// with the Add button, which then turns into the quantity stepper.
class RequestItemCard extends StatelessWidget {
  const RequestItemCard({
    required this.item,
    required this.storeName,
    required this.categoryName,
    required this.lines,
    required this.onAdd,
    required this.onRemoveLine,
    super.key,
  });

  final InventoryItem item;
  final String storeName;
  final String categoryName;

  /// This item's lines already in the request (one per chosen option).
  final List<RequestItemLine> lines;
  final VoidCallback onAdd;
  final ValueChanged<RequestItemLine> onRemoveLine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final description = item.description?.trim() ?? '';

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: lines.isEmpty
              ? theme.colorScheme.outlineVariant.withValues(alpha: 0.6)
              : theme.colorScheme.primary,
          width: lines.isEmpty ? 1 : 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.name,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (description.isNotEmpty)
              Text(
                description,
                style: muted,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            Text(
              [categoryName, storeName].where((s) => s.isNotEmpty).join(' · '),
              style: muted,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            if (lines.isEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: IcueButton(
                  label: 'Add',
                  leadingIcon: Icons.add_rounded,
                  onPressed: onAdd,
                ),
              )
            else
              for (final line in lines) ...[
                if (line.variantLabel case final label?)
                  Text(label, style: theme.textTheme.labelLarge),
                RequestQuantityStepper(
                  line: line,
                  onRemove: () => onRemoveLine(line),
                ),
                const SizedBox(height: 6),
              ],
            if (lines.any((line) => line.variant != null))
              TextButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add another option'),
              ),
          ],
        ),
      ),
    );
  }
}
