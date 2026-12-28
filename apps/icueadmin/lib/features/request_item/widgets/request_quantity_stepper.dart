import 'package:icue_ui/icue_ui.dart';
import 'package:icueadmin/features/request_item/models/request_item_line.dart';
import 'package:material_ui/material_ui.dart';

/// `[−] 3 [+] Packet` for one requested line. At 1 the minus becomes remove,
/// and the number can also be typed.
class RequestQuantityStepper extends StatelessWidget {
  const RequestQuantityStepper({
    required this.line,
    required this.onRemove,
    super.key,
  });

  final RequestItemLine line;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder(
          valueListenable: line.quantityController,
          builder: (context, _, _) {
            final removes = line.quantity <= 1;
            return IconButton.outlined(
              tooltip: removes ? 'Remove' : 'One less',
              onPressed: removes ? onRemove : line.decrement,
              icon: Icon(
                removes ? Icons.delete_outline_rounded : Icons.remove_rounded,
                size: 20,
              ),
            );
          },
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 64,
          child: TextField(
            controller: line.quantityController,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [decimalInputFormatter],
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            // White with a dark border: the themed grey fill looks disabled.
            decoration: InputDecoration(
              isDense: true,
              fillColor: theme.colorScheme.surface,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 8,
                horizontal: 4,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: theme.colorScheme.outline),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        IconButton.filled(
          tooltip: 'One more',
          onPressed: line.increment,
          // The app's icon theme is dark and would win over the button's own.
          icon: Icon(
            Icons.add_rounded,
            size: 20,
            color: theme.colorScheme.onPrimary,
          ),
        ),
        if (line.item.stockUnit.isNotEmpty) ...[
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              line.item.stockUnit,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ],
    );
  }
}
