import 'package:icue_payments/src/models/payment_charges.dart';
import 'package:icue_payments/src/models/payment_option.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:parent_l10n/parent_l10n.dart';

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
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topLeft,
                      child: feeKnown
                          ? Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: _FeeChip(
                                convFee: convFee,
                                hasConvFee: hasConvFee,
                                isCompact: isCompact,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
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
