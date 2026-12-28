import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/models/wallet.dart';
import 'package:parent_l10n/parent_l10n.dart';

/// Who gets how much, the fee and the payable total of a top-up.
class WalletSummaryCard extends StatelessWidget {
  const WalletSummaryCard({
    required this.topUp,
    required this.convenienceFee,
    required this.total,
    super.key,
  });

  final WalletTopUp topUp;

  /// Zero when no fee is shown.
  final num convenienceFee;
  final num total;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final bold = Theme.of(context).textTheme.titleMedium;
    Widget row(String label, num value, [TextStyle? style]) => Row(
      spacing: 12,
      children: [
        Expanded(child: Text(label, style: style)),
        Text(value.toRupees(), style: style),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          spacing: 8,
          children: [
            for (final entry in topUp.amounts.entries)
              row(entry.key.name, entry.value),
            if (convenienceFee > 0) row(l10n.convenienceFee, convenienceFee),
            const Divider(),
            row(l10n.totalAmount, total, bold),
          ],
        ),
      ),
    );
  }
}
