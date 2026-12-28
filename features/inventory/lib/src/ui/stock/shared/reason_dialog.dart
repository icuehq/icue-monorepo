import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for a mandatory reason; null when dismissed.
Future<String?> askReason(
  BuildContext context, {
  String title = 'Reject request',
  String action = 'Reject',
  String hint = 'Tell the requester why',
}) => showDialog<String>(
  context: context,
  builder: (context) {
    final reason = TextEditingController();
    String? error;
    return StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: reason,
          autofocus: true,
          maxLines: 3,
          maxLength: 500,
          decoration: InputDecoration(
            labelText: 'Reason',
            hintText: hint,
            errorText: error,
          ),
        ),
        actions: [
          IcueButton(
            label: 'Cancel',
            onPressed: () => Navigator.pop(context),
            variant: IcueButtonVariant.ghost,
          ),
          IcueButton(
            label: action,
            onPressed: () {
              if (reason.text.trim().isEmpty) {
                return setDialogState(() => error = 'A reason is required');
              }
              Navigator.pop(context, reason.text.trim());
            },
            variant: IcueButtonVariant.destructive,
          ),
        ],
      ),
    );
  },
);
