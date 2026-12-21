import 'package:flutter/services.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:parent_l10n/parent_l10n.dart';

/// Shown while the server cannot yet say whether the money arrived. It offers
/// no way to pay again.
class PaymentPendingCard extends StatelessWidget {
  const PaymentPendingCard({
    required this.orderId,
    required this.onCheckStatus,
    required this.onViewHistory,
    required this.onClose,
    this.historyLabel,
    super.key,
  });

  final String? orderId;
  final VoidCallback onCheckStatus;

  /// Null when there is no history to show.
  final VoidCallback? onViewHistory;
  final String? historyLabel;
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
        28,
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
                  color: Colors.amber.shade50,
                  border: Border.all(color: Colors.amber.shade300, width: 2),
                ),
                child: Icon(
                  Icons.hourglass_top_rounded,
                  size: isCompact ? 34 : 42,
                  color: Colors.amber.shade800,
                ),
              ),
              const SizedBox(height: 16),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  l10n.paymentPendingTitle,
                  textAlign: TextAlign.center,
                  style:
                      (isCompact
                              ? textTheme.titleLarge
                              : textTheme.headlineSmall)
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: Colors.amber.shade900,
                            letterSpacing: -0.3,
                          ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.paymentAwaitingConfirmation,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: isCompact ? 12 : 14,
                ),
              ),
              if (orderId != null) ...[
                const SizedBox(height: 16),
                InkWell(
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: orderId!));
                    if (context.mounted) {
                      IcueToast.info(context, l10n.orderIdCopiedToClipboard);
                    }
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant.withValues(
                          alpha: 0.5,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${l10n.transactionRef}: ',
                          style: textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            orderId!,
                            overflow: TextOverflow.ellipsis,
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
              ],
            ],
          ),
        ),
        const SizedBox(height: 28),
        FilledButton.icon(
          onPressed: onCheckStatus,
          style: FilledButton.styleFrom(
            minimumSize: Size.fromHeight(isCompact ? 46 : 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(
            l10n.checkPaymentStatus,
            style: TextStyle(
              fontSize: isCompact ? 14 : 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (onViewHistory != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onViewHistory,
            style: OutlinedButton.styleFrom(
              minimumSize: Size.fromHeight(isCompact ? 44 : 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              historyLabel ?? l10n.history,
              style: TextStyle(
                fontSize: isCompact ? 14 : 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        TextButton(onPressed: onClose, child: Text(l10n.cancelAndReturn)),
      ],
    );
  }
}
