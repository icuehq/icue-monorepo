import 'package:icueadmin/features/request_item/models/request_item_line.dart';
import 'package:icueadmin/features/request_item/widgets/request_quantity_stepper.dart';
import 'package:material_ui/material_ui.dart';

/// One line of "Your request", with the same stepper as the catalog.
class RequestSelectedItemCard extends StatelessWidget {
  const RequestSelectedItemCard({
    required this.line,
    required this.onRemove,
    super.key,
  });

  final RequestItemLine line;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [line.item.name, ?line.variantLabel].join(' · '),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          RequestQuantityStepper(line: line, onRemove: onRemove),
        ],
      ),
    );
  }
}
