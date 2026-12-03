import 'package:auth/auth.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/models/meal_order.dart';
import 'package:mess_meals/src/models/meals_config.dart';
import 'package:mess_meals/src/models/voucher_purchase.dart';
import 'package:mess_meals/src/providers/meals_provider.dart';
import 'package:mess_meals/src/ui/routing/mess_meals_router.dart';
import 'package:mess_meals/src/ui/widgets/payment_method_selector.dart';
import 'package:mess_meals/src/ui/widgets/payment_step_indicator.dart';
import 'package:parent_l10n/parent_l10n.dart';
import 'package:provider/provider.dart';

/// Price breakdown of the chosen vouchers, then on to the payment page.
class MealPurchaseSummaryPage extends StatefulWidget {
  const MealPurchaseSummaryPage({required this.selection, super.key});

  final MealSelection selection;

  @override
  State<MealPurchaseSummaryPage> createState() =>
      _MealPurchaseSummaryPageState();
}

class _MealPurchaseSummaryPageState extends State<MealPurchaseSummaryPage> {
  num _amount = 0;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final meals = context.read<MealsProvider>();
      _amount = widget.selection.totalFor(
        meals.config?.messConfig.vouchers ?? [],
      );
      if (_amount > 0 &&
          (meals.charges == null || meals.charges!.amount != _amount)) {
        meals.calculateCharges(_amount);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final meals = context.watch<MealsProvider>();
    final vouchers = meals.config?.messConfig.vouchers ?? [];
    final amount = widget.selection.totalFor(vouchers);
    final providerCharges = meals.charges;
    final charges =
        (providerCharges != null && providerCharges.amount == amount)
        ? providerCharges
        : null;
    final showFee =
        charges != null &&
        charges.showConvenienceFee &&
        (meals.config?.convenienceFeeEnabled ?? false);
    final effectiveTotal = charges?.total ?? amount;

    return Scaffold(
      backgroundColor: theme.colorScheme.primary,
      appBar: AppBar(
        title: Text(l10n.orderSummary),
        bottom: IcueContextBar(
          label: context.watch<ParentAuthProvider>().selectedStudent?.name,
        ),
      ),
      body: IcueSheetBody(
        loading: meals.loading,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  PaymentStepIndicator(
                    currentStep: 1,
                    labels: [
                      l10n.orderSummary,
                      l10n.paymentStep,
                      l10n.receiptStep,
                    ],
                  ),
                  const SizedBox(height: 16),
                  _OrderSummaryCard(
                    totalAmount: amount,
                    charges: charges,
                    showFee: showFee,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.selectedMealVouchers,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final entry in widget.selection.datesByVoucher.entries)
                    _VoucherItemCard(
                      voucher: vouchers
                          .where((v) => v.id == entry.key)
                          .firstOrNull,
                      dates: [...entry.value]..sort(),
                    ),
                ],
              ),
            ),
            PaymentStickyBottomBar(
              payableAmount: effectiveTotal,
              onProceed: () => context.push(
                MessMealsRoutes.paymentPath,
                extra: widget.selection,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderSummaryCard extends StatelessWidget {
  const _OrderSummaryCard({
    required this.totalAmount,
    required this.showFee,
    this.charges,
  });

  final num totalAmount;
  final bool showFee;
  final MealCharges? charges;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            primary.withValues(alpha: 0.08),
            primary.withValues(alpha: 0.02),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primary.withValues(alpha: 0.22), width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.orderSummary,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Icon(Icons.receipt_long_rounded, color: primary, size: 20),
              ],
            ),
            const SizedBox(height: 12),
            if (charges != null)
              _SummaryRow(label: l10n.subTotal, value: charges!.amount),
            if (showFee)
              _SummaryRow(
                label: l10n.convenienceFee,
                value: charges!.convenienceFee,
              ),
            const Divider(height: 24),
            _SummaryRow(
              label: l10n.totalAmount,
              value: charges?.total ?? totalAmount,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VoucherItemCard extends StatelessWidget {
  const _VoucherItemCard({required this.voucher, required this.dates});

  final MealVoucher? voucher;
  final List<DateTime> dates;

  @override
  Widget build(BuildContext context) {
    final voucher = this.voucher;
    if (voucher == null) return const SizedBox.shrink();
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final total = dates.length * voucher.price;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.restaurant_rounded,
                    color: primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        voucher.displayName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        l10n.daysTimesPrice(
                          dates.length,
                          voucher.price.toRupees(),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  total.toRupees(),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final d in dates)
                  Chip(
                    label: Text(d.toDisplayDate()),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value, this.style});

  final String label;
  final num value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value.toRupees(),
            style:
                style ??
                theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}
