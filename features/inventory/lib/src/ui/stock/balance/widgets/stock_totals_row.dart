import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Row count, total value and low-stock count above the Stock list. [totals] is null when unknown.
class StockTotalsRow extends StatelessWidget {
  const StockTotalsRow({required this.rows, required this.totals, super.key});

  final List<InventoryBalance> rows;
  final ({double value, int low})? totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final more = context.watch<StockProvider>().hasMoreBalances;
    final totals = this.totals;
    return Row(
      children: [
        Text(
          more
              ? '${rows.length}+ items'
              : '${rows.length} item${rows.length == 1 ? '' : 's'}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (totals != null) ...[
          const SizedBox(width: 12),
          Text(
            'Value: ${totals.value.toRupees()}',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (totals != null && totals.low > 0) ...[
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 13,
                  color: Colors.orange.shade900,
                ),
                const SizedBox(width: 3),
                Text(
                  '${totals.low} low stock',
                  style: TextStyle(
                    color: Colors.orange.shade900,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
