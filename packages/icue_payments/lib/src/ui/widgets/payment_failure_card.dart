import 'package:material_ui/material_ui.dart';
import 'package:parent_l10n/parent_l10n.dart';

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
