import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:invites/src/models/invite.dart';
import 'package:material_ui/material_ui.dart';

/// `MM/dd/yyyy` from the server to `05/03/2025`.
String inviteDay(String usDate) {
  final parts = usDate.split('/');
  if (parts.length != 3) return usDate;
  final date = DateTime.tryParse('${parts[2]}-${parts[0]}-${parts[1]}');
  return date?.toNumericDate() ?? usDate;
}

List<(String, String)> _rows(Invite invite) => [
  ('Date', inviteDay(invite.eventDate)),
  ('Time', invite.eventTime.toDisplayTime()),
  ('Venue', invite.venue),
  if (invite.invitedBy.isNotEmpty)
    (
      'Host',
      invite.inviterRole.isEmpty
          ? invite.invitedBy
          : '${invite.invitedBy} (${invite.inviterRole})',
    ),
];

/// The message sent along with the pass.
String visitorPassMessage(Invite invite, Invitee invitee, String school) => [
  'Dear ${invitee.name},',
  '',
  'You are invited to ${school.isEmpty ? 'our school' : school} '
      'for ${invite.inviteType}.',
  '',
  for (final (label, value) in _rows(invite)) '$label: $value',
  'Passcode: ${invitee.passcode}',
  '',
  'Please show the attached QR code at the entrance.',
].join('\n');

/// The guest's pass as a PNG card: school, guest, QR code, passcode and event.
Future<Uint8List> visitorPassPng({
  required Invite invite,
  required Invitee invitee,
  required String school,
  required Color color,
}) async {
  const width = 1080.0;
  const side = 80.0;
  const muted = Color(0xFF6B6880);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final fill = Paint()..color = color;
  var y = 0.0;

  TextPainter layout(
    String text,
    double size, {
    FontWeight weight = FontWeight.w500,
    Color ink = IcueBrandColors.text,
    double spacing = 0,
    double maxWidth = width - 2 * side,
  }) => TextPainter(
    text: TextSpan(
      text: text,
      style: IcueFonts.textStyle(
        fontSize: size,
        fontWeight: weight,
        color: ink,
      ).copyWith(letterSpacing: spacing),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);

  // Draws a centred block and moves down past it.
  void centred(TextPainter painter, {double gap = 0}) {
    painter.paint(canvas, Offset((width - painter.width) / 2, y));
    y += painter.height + gap;
    painter.dispose();
  }

  // White page; the image is cut to the final height below.
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, width, 4000),
    Paint()..color = Colors.white,
  );

  final title = layout(
    school.isEmpty ? 'Visitor Pass' : school,
    52,
    weight: FontWeight.w700,
    ink: Colors.white,
  );
  final subtitle = layout(
    'VISITOR PASS',
    28,
    weight: FontWeight.w600,
    ink: IcueBrandColors.prodSecondary,
    spacing: 8,
  );
  final header = 56 + title.height + 14 + subtitle.height + 56;
  canvas.drawRect(Rect.fromLTWH(0, 0, width, header), fill);
  y = 56;
  centred(title, gap: 14);
  centred(subtitle);
  y = header + 48;

  centred(layout(invitee.name, 56, weight: FontWeight.w700), gap: 8);
  centred(
    layout('${invite.visitorType} · ${invite.inviteType}', 32, ink: muted),
    gap: 24,
  );

  final codec = await ui.instantiateImageCodec(
    await IcueQrCode.toPng(invitee.passcode),
  );
  final qr = (await codec.getNextFrame()).image;
  codec.dispose();
  canvas.drawImage(qr, Offset((width - qr.width) / 2, y), Paint());
  y += qr.height;
  qr.dispose();
  centred(layout('Show this QR code at the entrance', 30, ink: muted), gap: 32);

  centred(layout('PASSCODE', 24, ink: muted, spacing: 6), gap: 6);
  centred(
    layout(
      invitee.passcode,
      64,
      weight: FontWeight.w700,
      ink: color,
      spacing: 10,
    ),
    gap: 40,
  );

  canvas.drawRect(
    Rect.fromLTWH(side, y, width - 2 * side, 2),
    Paint()..color = const Color(0xFFE4E2EC),
  );
  y += 40;

  const labelWidth = 200.0;
  for (final (label, value) in _rows(invite)) {
    final name = layout(label, 32, ink: muted, maxWidth: labelWidth);
    final text = layout(
      value,
      34,
      weight: FontWeight.w600,
      maxWidth: width - 2 * side - labelWidth,
    );
    name.paint(canvas, Offset(side, y + 2));
    text.paint(canvas, Offset(side + labelWidth, y));
    y += text.height + 22;
    name.dispose();
    text.dispose();
  }

  y += 34;
  canvas.drawRect(Rect.fromLTWH(0, y, width, 16), fill);
  y += 16;

  final picture = recorder.endRecording();
  final image = await picture.toImage(width.toInt(), y.ceil());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}
