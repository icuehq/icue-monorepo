import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:flutter/foundation.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:invites/src/models/invite.dart';
import 'package:invites/src/ui/widgets/visitor_pass.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:whatsapp_share_plus/whatsapp_share_plus.dart';

/// [mobile] as WhatsApp addresses it (`91` and ten digits), or null when it is
/// not an Indian mobile number. Accepts `+91`, `91`, `0091` and `0` prefixes.
String? whatsappNumber(String mobile) {
  final raw = mobile.trim();
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  // Another country's code must not be read as an Indian number.
  if (raw.startsWith('+') && !digits.startsWith('91')) return null;
  final local = digits.replaceFirst(RegExp(r'^0*(91)?0*(?=\d{10}$)'), '');
  return IndianPhoneValidator.validate(local) == null ? '91$local' : null;
}

/// Opens the guest's own WhatsApp chat with the pass attached. Returns false
/// where that is not possible: only Android can address an attachment.
Future<bool> _sendOnWhatsApp(String mobile, Uint8List png, String text) async {
  final phone = whatsappNumber(mobile);
  if (kIsWeb ||
      defaultTargetPlatform != TargetPlatform.android ||
      phone == null) {
    return false;
  }
  final installed = await WhatsAppShare.installedTargets();
  if (installed.isEmpty) return false;
  await WhatsAppShare.share(
    phone: phone,
    text: text,
    files: [ShareFile.fromBytes(png, name: 'visitor-pass.png')],
    target: installed.contains(WhatsAppTarget.standard)
        ? WhatsAppTarget.standard
        : WhatsAppTarget.business,
  );
  return true;
}

/// The pass image, with the school's name and logo and the app's colour.
Future<Uint8List> passImage(
  BuildContext context,
  Invite invite,
  Invitee invitee,
) async {
  final auth = context.read<AuthProvider>();
  final school = auth.schoolName ?? '';
  final color = Theme.of(context).colorScheme.primary;
  return visitorPassPng(
    invite: invite,
    invitee: invitee,
    school: school,
    color: color,
    logo: (await auth.branchLogo())?.bytes,
  );
}

/// Shares one guest's visitor pass. [context] is the button's: iPad anchors the
/// share sheet to it.
Future<void> sharePass(
  BuildContext context,
  Invite invite,
  Invitee invitee,
) async {
  final box = context.findRenderObject()! as RenderBox;
  final origin = box.localToGlobal(Offset.zero) & box.size;
  final school = context.read<AuthProvider>().schoolName ?? '';
  try {
    final png = await passImage(context, invite, invitee);
    final message = visitorPassMessage(invite, invitee, school);
    if (await _sendOnWhatsApp(invitee.mobile, png, message)) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png')],
        fileNameOverrides: const ['visitor-pass.png'],
        text: message,
        sharePositionOrigin: origin,
      ),
    );
  } catch (e, stack) {
    reportError(e, stack, 'sharePass');
    if (context.mounted) {
      IcueToast.error(context, 'Could not share the visitor pass.');
    }
  }
}

/// Shares one guest's visitor pass, with a QR code of their passcode.
class SharePassButton extends StatelessWidget {
  const SharePassButton({
    required this.invite,
    required this.invitee,
    super.key,
  });

  final Invite invite;
  final Invitee invitee;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.share_rounded),
    tooltip: 'Share visitor pass',
    onPressed: () => sharePass(context, invite, invitee),
  );
}
