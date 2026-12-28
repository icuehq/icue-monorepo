import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:material_ui/material_ui.dart';

/// Name, status, description and actions of one item. The actions sit beside
/// the name when there is room, under it on a phone.
class ItemHeaderCard extends StatelessWidget {
  const ItemHeaderCard({
    required this.item,
    required this.subtitle,
    required this.lowStock,
    required this.actions,
    super.key,
  });

  final InventoryItem item;

  /// Category and store line.
  final String subtitle;
  final bool lowStock;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final description = item.description?.trim() ?? '';

    final identity = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: item.active
                ? colors.primaryContainer
                : colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            switch (item.tracking) {
              Tracking.asset => Icons.devices_other_outlined,
              Tracking.batch => Icons.medication_outlined,
              Tracking.quantity => Icons.inventory_2_outlined,
            },
            size: 28,
            color: item.active ? colors.primary : colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  IcueStatusPill(
                    label: item.active ? 'Active' : 'Inactive',
                    color: item.active
                        ? colors.primary
                        : colors.onSurfaceVariant,
                  ),
                  IcueStatusPill(
                    label: item.tracking.label,
                    color: colors.secondary,
                  ),
                  if (lowStock)
                    IcueStatusPill(
                      label: 'Low stock',
                      color: colors.error,
                      icon: Icons.warning_amber_rounded,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
    final buttons = Wrap(spacing: 12, runSpacing: 8, children: actions);

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (constraints.maxWidth >= IcueBreakpoints.table)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: identity),
                    const SizedBox(width: 16),
                    buttons,
                  ],
                )
              else ...[
                identity,
                const SizedBox(height: 16),
                buttons,
              ],
              if (description.isNotEmpty) ...[
                const Divider(height: 32),
                Text(
                  description,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
