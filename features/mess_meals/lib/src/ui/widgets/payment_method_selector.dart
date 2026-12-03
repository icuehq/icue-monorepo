import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/models/voucher_purchase.dart';
import 'package:parent_l10n/parent_l10n.dart';

/// Payment methods presented in the checkout step with their Cashfree filters.
enum PaymentOption {
  upi(
    code: 'UPI',
    icon: Icons.qr_code_2_rounded,
    recommended: true,
    paymentMethodsFilters: <String, dynamic>{
      'methods': <String, dynamic>{
        'action': 'ALLOW',
        'values': <String>['upi'],
      },
    },
  ),
  debitCard(
    code: 'DEBIT_CARD',
    icon: Icons.credit_card_rounded,
    recommended: false,
    paymentMethodsFilters: <String, dynamic>{
      'methods': <String, dynamic>{
        'action': 'ALLOW',
        'values': <String>['debit_card'],
      },
    },
  ),
  creditCard(
    code: 'CREDIT_CARD',
    icon: Icons.credit_score_rounded,
    recommended: false,
    paymentMethodsFilters: <String, dynamic>{
      'methods': <String, dynamic>{
        'action': 'ALLOW',
        'values': <String>[
          'credit_card',
          'prepaid_card',
          'corporate_credit_card',
        ],
      },
    },
  ),
  netbanking(
    code: 'NET_BANKING',
    icon: Icons.account_balance_rounded,
    recommended: false,
    paymentMethodsFilters: <String, dynamic>{
      'methods': <String, dynamic>{
        'action': 'ALLOW',
        'values': <String>['netbanking'],
      },
    },
  );

  const PaymentOption({
    required this.code,
    required this.icon,
    required this.recommended,
    required this.paymentMethodsFilters,
  });

  final String code;
  final IconData icon;
  final bool recommended;
  final Map<String, dynamic> paymentMethodsFilters;

  String localizedTitle(ParentLocalizations l10n) => switch (this) {
    PaymentOption.upi => l10n.paymentUpiTitle,
    PaymentOption.debitCard => l10n.paymentDebitTitle,
    PaymentOption.creditCard => l10n.paymentCreditTitle,
    PaymentOption.netbanking => l10n.paymentNetBankingTitle,
  };

  String localizedSubtitle(ParentLocalizations l10n) => switch (this) {
    PaymentOption.upi => l10n.paymentUpiSubtitle,
    PaymentOption.debitCard => l10n.paymentDebitSubtitle,
    PaymentOption.creditCard => l10n.paymentCreditSubtitle,
    PaymentOption.netbanking => l10n.paymentNetBankingSubtitle,
  };
}

/// Selectable card representing one payment method with its per-method fee chip.
class PaymentOptionTile extends StatelessWidget {
  const PaymentOptionTile({
    required this.option,
    required this.baseAmount,
    required this.isSelected,
    required this.onTap,
    this.methodCharge,
    this.feeKnown = true,
    super.key,
  });

  final PaymentOption option;
  final num baseAmount;
  final bool isSelected;
  final VoidCallback onTap;
  final PaymentMethodCharge? methodCharge;

  /// False while the fee is unknown, so no fee claim is shown.
  final bool feeKnown;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final primary = theme.colorScheme.primary;
    final isCompact = MediaQuery.sizeOf(context).width < 360;

    final effectiveAmount = methodCharge?.total ?? baseAmount;
    final convFee = methodCharge?.convenienceFee ?? 0;
    final hasConvFee =
        (methodCharge?.showConvenienceFee ?? false) && convFee > 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isSelected ? primary.withValues(alpha: 0.04) : theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? primary
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          width: isSelected ? 2 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: primary.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 12 : 16,
            vertical: isCompact ? 12 : 14,
          ),
          child: Row(
            children: [
              Container(
                width: isCompact ? 40 : 48,
                height: isCompact ? 40 : 48,
                decoration: BoxDecoration(
                  color: isSelected
                      ? primary
                      : theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  option.icon,
                  color: isSelected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurfaceVariant,
                  size: isCompact ? 22 : 26,
                ),
              ),
              SizedBox(width: isCompact ? 10 : 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          option.localizedTitle(l10n),
                          style:
                              (isCompact
                                      ? textTheme.titleSmall
                                      : textTheme.titleMedium)
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: isSelected
                                        ? primary
                                        : textTheme.titleMedium?.color,
                                  ),
                        ),
                        if (option.recommended)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.shade600,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              l10n.recommendedBadge,
                              style: const TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      option.localizedSubtitle(l10n),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: isCompact ? 11 : 12,
                      ),
                    ),
                    if (feeKnown) ...[
                      const SizedBox(height: 6),
                      _FeeChip(
                        convFee: convFee,
                        hasConvFee: hasConvFee,
                        isCompact: isCompact,
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: isCompact ? 6 : 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      effectiveAmount.toRupees(),
                      style:
                          (isCompact
                                  ? textTheme.titleSmall
                                  : textTheme.titleMedium)
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: isSelected
                                    ? primary
                                    : theme.colorScheme.onSurface,
                              ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Radio<PaymentOption>(
                    value: option,
                    activeColor: primary,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeeChip extends StatelessWidget {
  const _FeeChip({
    required this.convFee,
    required this.hasConvFee,
    required this.isCompact,
  });

  final num convFee;
  final bool hasConvFee;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final bgColor = hasConvFee ? Colors.amber.shade50 : Colors.green.shade50;
    final borderColor = hasConvFee
        ? Colors.amber.shade300
        : Colors.green.shade300;
    final fgColor = hasConvFee ? Colors.amber.shade900 : Colors.green.shade700;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hasConvFee
                ? Icons.info_outline_rounded
                : Icons.check_circle_outline_rounded,
            size: 11,
            color: fgColor,
          ),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              hasConvFee
                  ? l10n.convFeeChip(convFee.toRupees())
                  : l10n.zeroExtraFee,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isCompact ? 9.5 : 10.5,
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sticky bottom bar showing total payable amount and the Pay button.
class PaymentStickyBottomBar extends StatelessWidget {
  const PaymentStickyBottomBar({
    required this.payableAmount,
    required this.onProceed,
    super.key,
  });

  final num payableAmount;

  /// Null disables the button.
  final VoidCallback? onProceed;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final primary = theme.colorScheme.primary;
    final isCompact = MediaQuery.sizeOf(context).width < 360;

    return Container(
      padding: EdgeInsets.fromLTRB(
        isCompact ? 12 : 16,
        10,
        isCompact ? 12 : 16,
        14,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Flexible(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.amountToPay,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: isCompact ? 11 : 12,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      payableAmount.toRupees(),
                      style:
                          (isCompact
                                  ? textTheme.titleMedium
                                  : textTheme.titleLarge)
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: primary,
                              ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: isCompact ? 10 : 16),
            Expanded(
              flex: 6,
              child: FilledButton(
                onPressed: onProceed,
                style: FilledButton.styleFrom(
                  minimumSize: Size.fromHeight(isCompact ? 46 : 50),
                  padding: EdgeInsets.symmetric(horizontal: isCompact ? 8 : 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_rounded, size: isCompact ? 15 : 17),
                      const SizedBox(width: 6),
                      Text(
                        l10n.proceedToPay,
                        style: TextStyle(
                          fontSize: isCompact ? 14 : 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: isCompact ? 15 : 17,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
