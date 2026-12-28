import 'package:go_router/go_router.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/inventory.dart';
import 'package:inventory/src/ui/stock/issues/widgets/issue_request_widgets.dart';
import 'package:inventory/src/ui/stock/shared/stock_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Stock already issued against [request]: confirm it was received, and record what comes back.
/// Draws nothing until there is an issue. Give it a new key to load again.
class IssueHistory extends StatefulWidget {
  const IssueHistory(this.request, {super.key});

  final InventoryIssueRequest request;

  @override
  State<IssueHistory> createState() => _IssueHistoryState();
}

class _IssueHistoryState extends State<IssueHistory> {
  List<InventoryIssue> _issues = const [];
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final issues = await context.read<StockProvider>().issuesOf(widget.request);
    if (mounted) setState(() => _issues = issues);
  }

  Future<void> _confirmReceipt(InventoryIssue issue) async {
    final confirmed = await IcueDialog.confirm(
      context,
      title: 'Confirm receipt?',
      message:
          'The items of ${issue.number} reached the person who asked for them.',
      confirmLabel: 'Confirm receipt',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    await stockSubmit(
      context,
      (stockProvider) =>
          stockProvider.act('inventory-issue-acknowledge', {'id': issue.id}),
      close: false,
      done: 'Receipt confirmed',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
  }

  Future<void> _return(InventoryIssue issue) async {
    await context.push(
      '${InventoryRoutes.inventoryIssueReturn}?id=${issue.id}',
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => _issues.isEmpty
      ? const SizedBox.shrink()
      : IssueSection(
          title: 'Issued (${_issues.length})',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, issue) in _issues.indexed) ...[
                if (index > 0) const Divider(height: 28),
                _IssueEntry(
                  issue: issue,
                  itemName: context.read<StockProvider>().itemName,
                  onConfirmReceipt: _busy ? null : () => _confirmReceipt(issue),
                  onReturn: _busy ? null : () => _return(issue),
                ),
              ],
            ],
          ),
        );
}

class _IssueEntry extends StatelessWidget {
  const _IssueEntry({
    required this.issue,
    required this.itemName,
    required this.onConfirmReceipt,
    required this.onReturn,
  });

  final InventoryIssue issue;
  final String Function(String itemId) itemName;
  final VoidCallback? onConfirmReceipt;
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(issue.number, style: theme.textTheme.titleSmall),
        Text(
          [
            ?issue.createdAt?.toIndianTime().toNumericDate(),
            issue.acknowledged ? 'Received' : 'Receipt not confirmed',
          ].join(' · '),
          style: muted,
        ),
        const SizedBox(height: 6),
        for (final line in issue.lineItems)
          Text(
            [
              '${itemName(line.itemId)} × ${line.quantity.toQuantityText()}',
              if (line.batchNumber != null) 'Batch ${line.batchNumber}',
              if (line.returned > 0)
                '${line.returned.toQuantityText()} returned',
            ].join(' · '),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!issue.acknowledged)
              IcueButton(
                label: 'Confirm receipt',
                onPressed: onConfirmReceipt,
                variant: IcueButtonVariant.outline,
                size: IcueButtonSize.small,
              ),
            if (issue.lineItems.any((line) => line.outstanding > 0))
              IcueButton(
                label: 'Return items',
                onPressed: onReturn,
                variant: IcueButtonVariant.outline,
                size: IcueButtonSize.small,
                leadingIcon: Icons.assignment_return_outlined,
              ),
          ],
        ),
      ],
    );
  }
}
