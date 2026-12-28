import 'package:icue_payments/src/models/payment_charges.dart';
import 'package:icue_payments/src/models/payment_option.dart';
import 'package:icue_payments/src/ui/widgets/payment_option_tile.dart';
import 'package:icue_payments/src/ui/widgets/payment_pay_bar.dart';
import 'package:icue_payments/src/ui/widgets/payment_step_indicator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:parent_l10n/parent_l10n.dart';

/// Builds the order summary from what [selectedOption] costs ([charge] is null
/// while unknown or when there are no fees).
typedef PaymentSummaryBuilder = Widget Function(
  PaymentMethodCharge? charge,
  PaymentOption selectedOption,
  bool chargesReady,
);

/// Step 1 of checkout: step indicator, expandable summary, payment methods,
/// and sticky pay bar.
class CheckoutStepView extends StatelessWidget {
  const CheckoutStepView({
    required this.baseAmount,
    required this.summaryBuilder,
    required this.selectedOption,
    required this.charges,
    required this.chargesReady,
    required this.chargesFailed,
    required this.onRetryCharges,
    required this.onSelectOption,
    required this.onProceed,
    super.key,
  });

  final num baseAmount;
  final PaymentSummaryBuilder summaryBuilder;
  final PaymentOption selectedOption;
  final PaymentCharges? charges;

  /// False until the payable total is known; paying is disabled meanwhile.
  final bool chargesReady;
  final bool chargesFailed;
  final VoidCallback onRetryCharges;
  final ValueChanged<PaymentOption> onSelectOption;
  final VoidCallback onProceed;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final primary = theme.colorScheme.primary;
    final isCompact = MediaQuery.sizeOf(context).width < 360;

    final selectedCharge = charges?.forOption(selectedOption);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              isCompact ? 12 : 16,
              isCompact ? 12 : 16,
              isCompact ? 12 : 16,
              24,
            ),
            children: [
              PaymentStepIndicator(
                currentStep: 1,
                labels: [l10n.reviewAndPay, l10n.receiptStep],
              ),
              SizedBox(height: isCompact ? 12 : 16),
              summaryBuilder(selectedCharge, selectedOption, chargesReady),
              SizedBox(height: isCompact ? 16 : 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      l10n.selectPaymentMethod,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (isCompact
                                  ? textTheme.labelMedium
                                  : textTheme.labelLarge)
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurfaceVariant,
                                letterSpacing: 0.8,
                              ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_user_rounded,
                        size: 14,
                        color: primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.securePercent,
                        style: textTheme.labelSmall?.copyWith(
                          color: primary,
                          fontWeight: FontWeight.w600,
                          fontSize: isCompact ? 10 : 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: isCompact ? 10 : 12),
              RadioGroup<PaymentOption>(
                groupValue: selectedOption,
                onChanged: (val) {
                  if (val != null) onSelectOption(val);
                },
                child: Column(
                  children: [
                    for (final option in PaymentOption.values)
                      PaymentOptionTile(
                        option: option,
                        baseAmount: baseAmount,
                        methodCharge: charges?.forOption(option),
                        feeKnown: chargesReady,
                        isSelected: option == selectedOption,
                        onTap: () => onSelectOption(option),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: chargesFailed
              ? ListTile(
                  leading: Icon(
                    Icons.error_outline_rounded,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(l10n.feeLoadFailed),
                  trailing: TextButton(
                    onPressed: onRetryCharges,
                    child: Text(l10n.tryAgain),
                  ),
                )
              : !chargesReady
              ? const LinearProgressIndicator()
              : const SizedBox.shrink(),
        ),
        PaymentStickyBottomBar(
          payableAmount: selectedCharge?.total ?? baseAmount,
          onProceed: chargesReady ? onProceed : null,
        ),
      ],
    );
  }
}
