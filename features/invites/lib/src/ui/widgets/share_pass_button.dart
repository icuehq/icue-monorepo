import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:invites/src/models/invite.dart';
import 'package:invites/src/ui/widgets/visitor_pass.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

/// Shares one guest's visitor pass, with a QR code of their passcode.
class SharePassButton extends StatelessWidget {
  const SharePassButton({
    required this.invite,
    required this.invitee,
    super.key,
  });

  final Invite invite;
  final Invitee invitee;

  Future<void> _share(BuildContext context) async {
    // iPad anchors the share sheet to the button.
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    final school = context.read<AuthProvider>().schoolName ?? '';
    final color = Theme.of(context).colorScheme.primary;
    try {
      final png = await visitorPassPng(
        invite: invite,
        invitee: invitee,
        school: school,
        color: color,
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(png, mimeType: 'image/png')],
          fileNameOverrides: const ['visitor-pass.png'],
          text: visitorPassMessage(invite, invitee, school),
          sharePositionOrigin: origin,
        ),
      );
    } catch (e, stack) {
      reportError(e, stack, 'SharePassButton.share');
      if (context.mounted) {
        IcueToast.error(context, 'Could not share the visitor pass.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.share_rounded),
    tooltip: 'Share visitor pass',
    onPressed: () => _share(context),
  );
}
