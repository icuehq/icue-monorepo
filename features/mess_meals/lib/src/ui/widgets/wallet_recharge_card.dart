import 'package:flutter/services.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/models/wallet.dart';
import 'package:mess_meals/src/ui/widgets/voucher_purchase_card.dart';
import 'package:parent_l10n/parent_l10n.dart';

class WalletRechargeCard extends StatelessWidget {
  const WalletRechargeCard({required this.recharge, super.key});

  final WalletRecharge recharge;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final (color, icon) = paymentStatusStyle(recharge.status);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Text(
                    recharge.amount.toRupees(),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IcueStatusPill(
                  label: recharge.status,
                  color: color,
                  icon: icon,
                  bordered: false,
                ),
              ],
            ),
            Text(recharge.paidAt.toNumericDateTime(), style: muted),
            Divider(height: 24, color: Colors.grey.shade300),
            for (final student in recharge.students)
              _AmountRow(label: student.name, amount: student.amount),
            if (recharge.convenienceFee > 0)
              _AmountRow(
                // The shared string ends in a colon, unwanted in a column.
                label: l10n.convenienceFee.replaceAll(':', ''),
                amount: recharge.convenienceFee,
              ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${l10n.referenceId}: ${recharge.referenceId}',
                    style: muted,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy, size: 18),
                  tooltip: MaterialLocalizations.of(context).copyButtonLabel,
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: recharge.referenceId),
                    );
                    if (context.mounted) {
                      IcueToast.success(context, l10n.referenceIdCopied);
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.amount});

  final String label;
  final num amount;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      spacing: 12,
      children: [
        Expanded(child: Text(label)),
        Text(
          amount.toRupees(),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
