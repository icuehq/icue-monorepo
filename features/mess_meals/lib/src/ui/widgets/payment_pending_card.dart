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
    super.key,
  });

  final String? orderId;
  final VoidCallback onCheckStatus;

  /// Null when there is no history to show.
  final VoidCallback? onViewHistory;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
      children: [
        Icon(
          Icons.hourglass_top_rounded,
          size: 56,
          color: Colors.orange.shade800,
        ),
        const SizedBox(height: 16),
        Text(
          l10n.paymentPendingTitle,
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(l10n.paymentAwaitingConfirmation, textAlign: TextAlign.center),
        if (orderId != null) ...[
          const SizedBox(height: 16),
          SelectableText(
            '${l10n.transactionRef}: $orderId',
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 28),
        FilledButton.icon(
          onPressed: onCheckStatus,
          icon: const Icon(Icons.refresh_rounded),
          label: Text(l10n.checkPaymentStatus),
        ),
        const SizedBox(height: 12),
        if (onViewHistory != null)
          OutlinedButton(
            onPressed: onViewHistory,
            child: Text(l10n.vouchersHistory),
          ),
        const SizedBox(height: 8),
        TextButton(onPressed: onClose, child: Text(l10n.cancelAndReturn)),
      ],
    );
  }
}
