import 'package:icue_ui/icue_ui.dart';
import 'package:icueadmin/features/request_item/models/request_item_line.dart';
import 'package:icueadmin/features/request_item/widgets/request_selected_item_card.dart';
import 'package:material_ui/material_ui.dart';

/// Summary panel showing selected items grouped by store, request purpose, and submission action.
class RequestSummaryPanel extends StatefulWidget {
  const RequestSummaryPanel({
    required this.lines,
    required this.purposeController,
    required this.isSubmitting,
    required this.onSubmit,
    required this.onRemoveLine,
    required this.onClearAll,
    required this.storeName,
    this.fullPage = false,
    super.key,
  });

  final List<RequestItemLine> lines;
  final TextEditingController purposeController;
  final bool isSubmitting;
  final VoidCallback onSubmit;
  final void Function(RequestItemLine line) onRemoveLine;
  final VoidCallback onClearAll;
  final String Function(String storeId) storeName;

  /// Fills its own screen (the app bar is the title) instead of a side card.
  final bool fullPage;

  @override
  State<RequestSummaryPanel> createState() => _RequestSummaryPanelState();
}

class _RequestSummaryPanelState extends State<RequestSummaryPanel> {
  /// Shown above the button: a snack bar would sit behind the sheet.
  String? _error;

  void _send() {
    final error = widget.lines.any((line) => line.quantity <= 0)
        ? 'Enter a quantity for every item'
        : widget.purposeController.text.trim().isEmpty
        ? 'Write what the items are needed for'
        : null;
    setState(() => _error = error);
    if (error == null) widget.onSubmit();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byStore = <String, List<RequestItemLine>>{};
    for (final line in widget.lines) {
      byStore.putIfAbsent(line.item.storeId, () => []).add(line);
    }
    final requests = {
      for (final line in widget.lines)
        (line.item.storeId, line.item.categoryId),
    }.length;

    return Container(
      decoration: widget.fullPage
          ? null
          : BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          if (!widget.fullPage) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer.withValues(
                        alpha: 0.5,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.assignment_outlined,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          'Your request',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.lines.isNotEmpty)
                    TextButton.icon(
                      onPressed: widget.isSubmitting ? null : widget.onClearAll,
                      icon: Icon(
                        Icons.clear_all_rounded,
                        size: 16,
                        color: theme.colorScheme.error,
                      ),
                      label: Text(
                        'Clear',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.error,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
          ],

          // Body
          if (widget.lines.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.shopping_basket_outlined,
                      size: 32,
                      color: theme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.7,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Nothing added yet',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap "Add" on each item you need.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Flexible(
              fit: widget.fullPage ? FlexFit.tight : FlexFit.loose,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // One request is raised per store and category.
                    if (requests > 1) ...[
                      Text(
                        'These will be sent as $requests separate requests.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Groups by Store
                    for (final entry in byStore.entries) ...[
                      Row(
                        children: [
                          Icon(
                            Icons.storefront_rounded,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              widget.storeName(entry.key),
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '${entry.value.length} ${entry.value.length == 1 ? 'item' : 'items'}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final line in entry.value) ...[
                        RequestSelectedItemCard(
                          line: line,
                          onRemove: () => widget.onRemoveLine(line),
                        ),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 8),
                    ],

                    const SizedBox(height: 8),
                    IcueTextField(
                      controller: widget.purposeController,
                      label: 'What is it needed for? *',
                      hintText:
                          'e.g. Science lab experiments, classroom supplies...',
                      icon: Icons.notes_rounded,
                      maxLines: 2,
                      maxLength: 500,
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  error,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: IcueButton(
                label: widget.isSubmitting ? 'Sending…' : 'Send request',
                onPressed: widget.isSubmitting ? null : _send,
                leadingIcon: Icons.send_rounded,
                isFullWidth: true,
                isLoading: widget.isSubmitting,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
