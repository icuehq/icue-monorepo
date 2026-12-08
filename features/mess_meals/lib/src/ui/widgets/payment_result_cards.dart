import 'package:auth/auth.dart';
import 'package:flutter/services.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mess_meals/src/ui/widgets/payment_method_selector.dart';
import 'package:parent_l10n/parent_l10n.dart';

/// Animated gateway loading / verification view.
class PaymentLoadingCard extends StatelessWidget {
  const PaymentLoadingCard({this.message, super.key});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final primary = theme.colorScheme.primary;
    final isCompact = MediaQuery.sizeOf(context).width < 360;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 16 : 24,
          vertical: 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.95, end: 1.05),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeInOut,
              builder: (context, scale, _) => Transform.scale(
                scale: scale,
                child: Container(
                  width: isCompact ? 68 : 80,
                  height: isCompact ? 68 : 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primary.withValues(alpha: 0.1),
                  ),
                  child: Center(
                    child: SizedBox(
                      width: isCompact ? 42 : 52,
                      height: isCompact ? 42 : 52,
                      child: CircularProgressIndicator(
                        strokeWidth: 3.5,
                        color: primary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              message ?? l10n.connectingToGateway,
              textAlign: TextAlign.center,
              style: (isCompact ? textTheme.titleSmall : textTheme.titleMedium)
                  ?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: Colors.amber.shade900,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      l10n.dontCloseApp,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: isCompact ? 11 : 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.amber.shade900,
                      ),
                    ),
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

/// Digital receipt view shown after server-verified payment success.
class PaymentSuccessCard extends StatelessWidget {
  const PaymentSuccessCard({
    required this.orderId,
    required this.amount,
    required this.paymentOption,
    required this.timestamp,
    required this.student,
    required this.onViewVouchers,
    required this.onClose,
    this.message,
    super.key,
  });

  final String? orderId;
  final num amount;
  final PaymentOption paymentOption;
  final DateTime timestamp;
  final ParentStudent? student;

  /// Replaces the vouchers text for other kinds of payment.
  final String? message;

  /// Null hides the button.
  final VoidCallback? onViewVouchers;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final primary = theme.colorScheme.primary;
    final isCompact = MediaQuery.sizeOf(context).width < 360;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        isCompact ? 16 : 20,
        20,
        isCompact ? 16 : 20,
        28,
      ),
      children: [
        Center(
          child: Column(
            children: [
              Container(
                width: isCompact ? 60 : 72,
                height: isCompact ? 60 : 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.green.shade50,
                  border: Border.all(color: Colors.green.shade200, width: 2),
                ),
                child: Icon(
                  Icons.check_circle_rounded,
                  size: isCompact ? 38 : 48,
                  color: Colors.green.shade600,
                ),
              ),
              const SizedBox(height: 14),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  l10n.paymentSuccessful,
                  textAlign: TextAlign.center,
                  style:
                      (isCompact
                              ? textTheme.titleLarge
                              : textTheme.headlineSmall)
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: Colors.green.shade800,
                            letterSpacing: -0.3,
                          ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                message ?? l10n.vouchersActivated,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: isCompact ? 12 : 14,
                ),
              ),
              const SizedBox(height: 14),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  amount.toRupees(),
                  style:
                      (isCompact
                              ? textTheme.headlineMedium
                              : textTheme.headlineLarge)
                          ?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: primary,
                            letterSpacing: -0.5,
                          ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      size: 14,
                      color: Colors.green.shade700,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l10n.paymentVerified,
                      style: TextStyle(
                        fontSize: isCompact ? 10 : 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.green.shade800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 12 : 16,
            vertical: isCompact ? 12 : 16,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.receipt_outlined,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.transactionDetails,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurfaceVariant,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Divider(
                height: 1,
                thickness: 1,
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 8),
              if (orderId != null)
                _ReceiptRow(
                  label: l10n.transactionRef,
                  child: InkWell(
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: orderId!));
                      if (context.mounted) {
                        IcueToast.info(context, l10n.orderIdCopiedToClipboard);
                      }
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              orderId!,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(Icons.copy_rounded, size: 15, color: primary),
                        ],
                      ),
                    ),
                  ),
                ),
              _ReceiptRow(
                label: l10n.paymentDateLabel,
                value: timestamp.toDisplayDateTime(),
              ),
              _ReceiptRow(
                label: l10n.paymentMethodLabel,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      paymentOption.icon,
                      size: 15,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        paymentOption.localizedTitle(l10n),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (student != null) ...[
                _ReceiptRow(label: l10n.studentNameLabel, value: student!.name),
                if (student!.admissionNumber.isNotEmpty)
                  _ReceiptRow(
                    label: l10n.admissionNoLabel,
                    value: student!.admissionNumber,
                  ),
              ],
              _ReceiptRow(
                label: l10n.statusLabel,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 13,
                        color: Colors.green.shade700,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.paidStatus,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.green.shade800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        if (onViewVouchers != null)
          FilledButton.icon(
            onPressed: onViewVouchers,
            style: FilledButton.styleFrom(
              minimumSize: Size.fromHeight(isCompact ? 46 : 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.restaurant_menu_rounded),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                l10n.viewMyMealPasses,
                style: TextStyle(
                  fontSize: isCompact ? 14 : 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: onClose,
          style: OutlinedButton.styleFrom(
            minimumSize: Size.fromHeight(isCompact ? 44 : 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              l10n.backToHome,
              style: TextStyle(
                fontSize: isCompact ? 14 : 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({required this.label, this.value, this.child});

  final String label;
  final String? value;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Align(
              alignment: Alignment.centerRight,
              child: value != null
                  ? Text(
                      value!,
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    )
                  : child ?? const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Payment failure recovery view with retry, method switch, and cancel actions.
class PaymentFailureCard extends StatelessWidget {
  const PaymentFailureCard({
    required this.message,
    required this.onRetry,
    required this.onChangeMethod,
    required this.onClose,
    super.key,
  });

  final String? message;
  final VoidCallback onRetry;
  final VoidCallback onChangeMethod;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final isCompact = MediaQuery.sizeOf(context).width < 360;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        isCompact ? 16 : 20,
        24,
        isCompact ? 16 : 20,
        32,
      ),
      children: [
        Center(
          child: Column(
            children: [
              Container(
                width: isCompact ? 60 : 72,
                height: isCompact ? 60 : 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.red.shade50,
                  border: Border.all(color: Colors.red.shade200, width: 2),
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  size: isCompact ? 36 : 44,
                  color: Colors.red.shade600,
                ),
              ),
              const SizedBox(height: 16),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  l10n.paymentNotCompleted,
                  textAlign: TextAlign.center,
                  style:
                      (isCompact
                              ? textTheme.titleLarge
                              : textTheme.headlineSmall)
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: Colors.red.shade700,
                            letterSpacing: -0.3,
                          ),
                ),
              ),
              const SizedBox(height: 8),
              if (message != null)
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: isCompact ? 12 : 14,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Container(
          padding: EdgeInsets.all(isCompact ? 12 : 14),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.shield_outlined,
                color: theme.colorScheme.primary,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.refundGuaranteeNotice,
                  style: TextStyle(
                    fontSize: isCompact ? 11 : 12,
                    height: 1.4,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        FilledButton.icon(
          onPressed: onRetry,
          style: FilledButton.styleFrom(
            minimumSize: Size.fromHeight(isCompact ? 46 : 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.refresh_rounded),
          label: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              l10n.retryPayment,
              style: TextStyle(
                fontSize: isCompact ? 14 : 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: onChangeMethod,
          style: OutlinedButton.styleFrom(
            minimumSize: Size.fromHeight(isCompact ? 44 : 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              l10n.changePaymentMethod,
              style: TextStyle(
                fontSize: isCompact ? 14 : 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: onClose, child: Text(l10n.cancelAndReturn)),
      ],
    );
  }
}
