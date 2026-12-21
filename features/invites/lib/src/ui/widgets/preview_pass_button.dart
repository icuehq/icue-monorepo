import 'package:api_client/api_client.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:invites/src/models/invite.dart';
import 'package:invites/src/ui/widgets/share_pass_button.dart';
import 'package:material_ui/material_ui.dart';

/// Shows one guest's visitor pass as it will be sent, with a Share button.
class PreviewPassButton extends StatelessWidget {
  const PreviewPassButton({
    required this.invite,
    required this.invitee,
    super.key,
  });

  final Invite invite;
  final Invitee invitee;

  Future<void> _preview(BuildContext context) async {
    try {
      final png = await passImage(context, invite, invitee);
      if (!context.mounted) return;
      await IcueDialog.show<void>(
        context,
        title: 'Visitor Pass',
        content: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            png,
            semanticLabel: 'Visitor pass for ${invitee.name}',
          ),
        ),
        primaryAction: IcueDialogAction(
          label: 'Share',
          icon: Icons.share_rounded,
          onPressed: () {
            // The list may have refreshed behind the dialog.
            if (!context.mounted) return;
            Navigator.of(context, rootNavigator: true).pop();
            sharePass(context, invite, invitee);
          },
        ),
      );
    } catch (e, stack) {
      reportError(e, stack, 'PreviewPassButton.preview');
      if (context.mounted) {
        IcueToast.error(context, 'Could not open the visitor pass.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.visibility_outlined),
    tooltip: 'Preview visitor pass',
    onPressed: () => _preview(context),
  );
}
