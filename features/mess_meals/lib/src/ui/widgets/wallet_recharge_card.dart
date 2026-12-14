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
    final text = Theme.of(context).textTheme;
    final (color, icon) = paymentStatusStyle(recharge.status);
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        title: Text(
          recharge.amount.toRupees(),
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          [
            recharge.paidAt.toNumericDateTime(),
            '${l10n.referenceId}: ${recharge.referenceId}',
            for (final student in recharge.students)
              '${student.name}: ${student.amount.toRupees()}',
            if (recharge.convenienceFee > 0)
              '${l10n.convenienceFee} ${recharge.convenienceFee.toRupees()}',
          ].join('\n'),
        ),
        trailing: IcueStatusPill(
          label: recharge.status,
          color: color,
          icon: icon,
          bordered: false,
        ),
      ),
    );
  }
}
