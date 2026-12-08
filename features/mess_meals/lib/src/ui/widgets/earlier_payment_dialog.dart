import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:parent_l10n/parent_l10n.dart';

/// Asks before a new order is created while [orderId] could still cost money.
Future<bool> confirmNewPayment(
  BuildContext context, {
  required String orderId,
  required bool wasPaid,
  bool wallet = false,
}) async {
  final l10n = ParentLocalizations.of(context);
  void close(bool result) =>
      Navigator.of(context, rootNavigator: true).pop(result);
  final confirmed = await IcueDialog.show<bool>(
    context,
    title: l10n.earlierPaymentTitle,
    description: wasPaid
        ? wallet
              ? l10n.earlierTopUpPaid(orderId)
              : l10n.earlierPaymentPaid(orderId)
        : l10n.earlierPaymentUnfinished(orderId),
    size: IcueDialogSize.small,
    dismissible: false,
    secondaryAction: IcueDialogAction(
      label: l10n.cancelAndReturn,
      variant: IcueButtonVariant.ghost,
      onPressed: () => close(false),
    ),
    primaryAction: IcueDialogAction(
      label: l10n.startNewPayment,
      onPressed: () => close(true),
    ),
  );
  return confirmed ?? false;
}
