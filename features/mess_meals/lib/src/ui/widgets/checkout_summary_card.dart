import 'package:auth/auth.dart';
import 'package:flutter/services.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/models/meal_order.dart';
import 'package:mess_meals/src/models/voucher_date_rules.dart';
import 'package:parent_l10n/parent_l10n.dart';

/// Expandable order summary card shown at the top of the checkout step.
class CheckoutSummaryCard extends StatefulWidget {
  const CheckoutSummaryCard({
    required this.baseVoucherAmount,
    required this.convenienceFee,
    required this.showConvenienceFee,
    required this.effectivePayableAmount,
    required this.selectedOptionTitle,
    required this.daysEligible,
    required this.datesApplied,
    required this.selectedVouchers,
    required this.student,
    this.feeKnown = true,
    super.key,
  });

  final bool feeKnown;
  final num baseVoucherAmount;
  final num convenienceFee;
  final bool showConvenienceFee;
  final num effectivePayableAmount;
  final String selectedOptionTitle;
  final List<DaysEligible> daysEligible;
  final List<Map<String, dynamic>> datesApplied;
  final Map<String, List<DateTime>>? selectedVouchers;
  final ParentStudent? student;

  @override
  State<CheckoutSummaryCard> createState() => _CheckoutSummaryCardState();
}

class _CheckoutSummaryCardState extends State<CheckoutSummaryCard> {
  bool _expanded = false;

  List<String> _formattedDatesFor(DaysEligible item) {
    final direct = widget.selectedVouchers?[item.id];
    if (direct != null && direct.isNotEmpty) {
      return ([...direct]..sort()).map((d) => d.toDisplayDate()).toList();
    }
    if (widget.datesApplied.isNotEmpty) {
      final dates = <String>{};
      for (final d in widget.datesApplied) {
        final type = d['Type'];
        final dateStr = d['Date']?.toString();
        if (item.types.contains(type) &&
            dateStr != null &&
            dateStr.isNotEmpty) {
          dates.add(VoucherDateRules.parseServerDate(dateStr).toDisplayDate());
        }
      }
      if (dates.isNotEmpty) return dates.toList();
    }
    if (item.effectiveDate.isNotEmpty) {
      return [
        VoucherDateRules.parseServerDate(item.effectiveDate).toDisplayDate(),
      ];
    }
    return const <String>[];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final primary = theme.colorScheme.primary;
    final isCompact = MediaQuery.sizeOf(context).width < 360;
    final totalDaysCount = widget.daysEligible.fold<int>(
      0,
      (sum, d) => sum + d.days,
    );

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _expanded
              ? primary.withValues(alpha: 0.4)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          width: _expanded ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _expanded = !_expanded);
              },
              child: Padding(
                padding: EdgeInsets.all(isCompact ? 12 : 16),
                child: Row(
                  children: [
                    Container(
                      width: isCompact ? 38 : 44,
                      height: isCompact ? 38 : 44,
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.receipt_long_rounded,
                        color: primary,
                        size: isCompact ? 20 : 22,
                      ),
                    ),
                    SizedBox(width: isCompact ? 10 : 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.orderSummary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface,
                              fontSize: isCompact ? 14 : null,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (widget.daysEligible.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: primary.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    l10n.itemsCount(widget.daysEligible.length),
                                    style: TextStyle(
                                      fontSize: isCompact ? 10 : 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: primary,
                                    ),
                                  ),
                                ),
                              Text(
                                totalDaysCount > 0
                                    ? l10n.mealDaysCount(totalDaysCount)
                                    : l10n.mealVoucherPurchase,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: isCompact ? 11 : 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            widget.effectivePayableAmount.toRupees(),
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: primary,
                              fontSize: isCompact ? 14 : null,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _expanded ? l10n.hideLabel : l10n.detailsLabel,
                              style: TextStyle(
                                fontSize: isCompact ? 11 : 12,
                                fontWeight: FontWeight.w600,
                                color: primary,
                              ),
                            ),
                            const SizedBox(width: 2),
                            AnimatedRotation(
                              turns: _expanded ? 0.5 : 0.0,
                              duration: const Duration(milliseconds: 240),
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: isCompact ? 16 : 18,
                                color: primary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            AnimatedCrossFade(
              firstChild: const SizedBox.shrink(),
              secondChild: _ExpandedBody(
                isCompact: isCompact,
                student: widget.student,
                daysEligible: widget.daysEligible,
                formattedDatesFor: _formattedDatesFor,
                baseVoucherAmount: widget.baseVoucherAmount,
                convenienceFee: widget.convenienceFee,
                showConvenienceFee: widget.showConvenienceFee,
                feeKnown: widget.feeKnown,
                selectedOptionTitle: widget.selectedOptionTitle,
                effectivePayableAmount: widget.effectivePayableAmount,
              ),
              crossFadeState: _expanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 260),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpandedBody extends StatelessWidget {
  const _ExpandedBody({
    required this.isCompact,
    required this.student,
    required this.daysEligible,
    required this.formattedDatesFor,
    required this.baseVoucherAmount,
    required this.convenienceFee,
    required this.showConvenienceFee,
    required this.feeKnown,
    required this.selectedOptionTitle,
    required this.effectivePayableAmount,
  });

  final bool isCompact;
  final ParentStudent? student;
  final List<DaysEligible> daysEligible;
  final List<String> Function(DaysEligible) formattedDatesFor;
  final num baseVoucherAmount;
  final num convenienceFee;
  final bool showConvenienceFee;
  final bool feeKnown;
  final String selectedOptionTitle;
  final num effectivePayableAmount;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final primary = theme.colorScheme.primary;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest.withValues(alpha: 0.6),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          isCompact ? 12 : 16,
          4,
          isCompact ? 12 : 16,
          isCompact ? 12 : 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Divider(
              height: 1,
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 14),
            if (student != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.4,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.3,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.person_outline_rounded,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        student!.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (student!.admissionNumber.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        '#${student!.admissionNumber}',
                        style: textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (daysEligible.isNotEmpty) ...[
              Text(
                l10n.itemBreakdown,
                style: textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 8),
              for (final item in daysEligible)
                _ItemCard(item: item, dates: formattedDatesFor(item)),
              const SizedBox(height: 8),
            ],
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primary.withValues(alpha: 0.15)),
              ),
              child: Column(
                children: [
                  _BreakdownRow(
                    label: l10n.baseVoucherAmount,
                    value: baseVoucherAmount.toRupees(),
                  ),
                  const SizedBox(height: 4),
                  if (showConvenienceFee && convenienceFee > 0)
                    _BreakdownRow(
                      label: l10n.convenienceFeeForMethod(selectedOptionTitle),
                      value: convenienceFee.toRupees(),
                    )
                  else if (feeKnown)
                    _BreakdownRow(
                      label: l10n.convenienceFeeForMethod(selectedOptionTitle),
                      value: l10n.freeZero,
                      isFree: true,
                    ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.totalPayable,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          effectivePayableAmount.toRupees(),
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item, required this.dates});

  final DaysEligible item;
  final List<String> dates;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final primary = theme.colorScheme.primary;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.restaurant_menu_rounded,
                  size: 16,
                  color: primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.daysTimesPrice(item.days, item.price.toRupees()),
                      style: textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topRight,
                child: Text(
                  item.amount.toRupees(),
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
          if (dates.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final dateStr in dates)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      dateStr,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.value,
    this.isFree = false,
  });

  final String label;
  final String value;
  final bool isFree;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
          ),
        ),
        const SizedBox(width: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            value,
            style: textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: isFree ? Colors.green.shade700 : null,
            ),
          ),
        ),
      ],
    );
  }
}
