import 'package:auth/auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/models/meal_order.dart';
import 'package:mess_meals/src/models/voucher_purchase.dart';
import 'package:mess_meals/src/models/wallet.dart';
import 'package:mess_meals/src/ui/widgets/checkout_summary_card.dart';
import 'package:mess_meals/src/ui/widgets/payment_method_selector.dart';
import 'package:mess_meals/src/ui/widgets/payment_step_indicator.dart';
import 'package:mess_meals/src/ui/widgets/wallet_summary_card.dart';
import 'package:parent_l10n/parent_l10n.dart';

/// Step 1 of checkout: step indicator, expandable summary, payment methods,
/// and sticky pay bar.
class CheckoutStepView extends StatelessWidget {
  const CheckoutStepView({
    required this.baseAmount,
    required this.order,
    required this.selectedVouchers,
    required this.selectedOption,
    required this.charges,
    required this.chargesReady,
    required this.chargesFailed,
    required this.onRetryCharges,
    required this.student,
    required this.onSelectOption,
    required this.onProceed,
    this.topUp,
    super.key,
  });

  final num baseAmount;

  /// Set for a wallet top-up, which has no vouchers to list.
  final WalletTopUp? topUp;
  final MealOrder? order;
  final Map<String, List<DateTime>>? selectedVouchers;
  final PaymentOption selectedOption;
  final MealCharges? charges;

  /// False until the payable total is known; paying is disabled meanwhile.
  final bool chargesReady;
  final bool chargesFailed;
  final VoidCallback onRetryCharges;
  final ParentStudent? student;
  final ValueChanged<PaymentOption> onSelectOption;
  final VoidCallback onProceed;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final primary = theme.colorScheme.primary;
    final isCompact = MediaQuery.sizeOf(context).width < 360;

    final selectedMethodCharge = charges?.chargeForMethod(selectedOption.code);
    final effectivePayable =
        selectedMethodCharge?.total ?? charges?.total ?? baseAmount;
    final baseVoucherAmount =
        selectedMethodCharge?.amount ?? charges?.amount ?? baseAmount;
    final convFee =
        selectedMethodCharge?.convenienceFee ?? charges?.convenienceFee ?? 0;
    final showConvFee =
        selectedMethodCharge?.showConvenienceFee ??
        charges?.showConvenienceFee ??
        false;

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
              if (topUp case final topUp?)
                WalletSummaryCard(
                  topUp: topUp,
                  convenienceFee: showConvFee ? convFee : 0,
                  total: effectivePayable,
                )
              else
                CheckoutSummaryCard(
                  baseVoucherAmount: baseVoucherAmount,
                  convenienceFee: convFee,
                  showConvenienceFee: showConvFee,
                  feeKnown: chargesReady,
                  effectivePayableAmount: effectivePayable,
                  selectedOptionTitle: selectedOption.localizedTitle(l10n),
                  daysEligible: order?.daysEligible ?? const <DaysEligible>[],
                  datesApplied:
                      order?.datesApplied ?? const <Map<String, dynamic>>[],
                  selectedVouchers: selectedVouchers,
                  student: student,
                ),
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
                        methodCharge: charges?.chargeForMethod(option.code),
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
        if (chargesFailed)
          ListTile(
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
        else if (!chargesReady)
          const LinearProgressIndicator(),
        PaymentStickyBottomBar(
          payableAmount: effectivePayable,
          onProceed: chargesReady ? onProceed : null,
        ),
      ],
    );
  }
}
