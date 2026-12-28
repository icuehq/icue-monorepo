import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:api_client/api_client.dart';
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

/// The guest's pass as a PNG ticket: school, guest and event on top, and the QR
/// code and passcode on the stub below the tear line.
Future<Uint8List> visitorPassPng({
  required Invite invite,
  required Invitee invitee,
  required String school,
  required Color color,
  Uint8List? logo,
}) async {
  const width = 1080.0;
  const side = 64.0; // where the ticket's text starts
  const contentWidth = width - 2 * side;
  const muted = Color(0xFF6B6880);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  var y = 0.0;

  TextPainter layout(
    String text,
    double size, {
    FontWeight weight = FontWeight.w500,
    Color ink = IcueBrandColors.text,
    double spacing = 0,
    double maxWidth = contentWidth,
    TextAlign align = TextAlign.left,
  }) => TextPainter(
    text: TextSpan(
      text: text,
      style: IcueFonts.textStyle(
        fontSize: size,
        fontWeight: weight,
        color: ink,
      ).copyWith(letterSpacing: spacing),
    ),
    textAlign: align,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);

  void paint(TextPainter painter, double x, double top) {
    painter
      ..paint(canvas, Offset(x, top))
      ..dispose();
  }

  // Draws a centred line and moves down past it.
  void centred(TextPainter painter, {double gap = 0}) {
    final height = painter.height;
    paint(painter, (width - painter.width) / 2, y);
    y += height + gap;
  }

  // Header on white: the logo, or without one an icon and the school name.
  ui.Image? crest;
  if (logo != null) {
    try {
      final codec = await ui.instantiateImageCodec(logo);
      crest = (await codec.getNextFrame()).image;
      codec.dispose();
    } catch (error, stack) {
      // A broken logo must not stop the pass; the icon stands in.
      reportError(error, stack, 'visitorPassPng.logo');
    }
  }
  y += 48;
  if (crest != null) {
    const logoHeight = 170.0;
    paintImage(
      canvas: canvas,
      rect: Rect.fromLTWH(side, y, contentWidth, logoHeight),
      image: crest,
      fit: BoxFit.contain,
    );
    crest.dispose();
    y += logoHeight + 40;
  } else {
    final icon = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(Icons.school_rounded.codePoint),
        style: TextStyle(
          fontFamily: Icons.school_rounded.fontFamily,
          fontSize: 140,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    centred(icon, gap: 12);
    centred(
      layout(
        school.isEmpty ? 'Our School' : school,
        36,
        weight: FontWeight.w700,
        ink: color,
        align: TextAlign.center,
      ),
      gap: 36,
    );
  }

  // School colour band with a gold edge: what this is.
  final pass = layout(
    'VISITOR PASS',
    40,
    weight: FontWeight.w700,
    ink: Colors.white,
    spacing: 8,
  );
  final band = pass.height + 32;
  canvas.drawRect(Rect.fromLTWH(0, y, width, band), Paint()..color = color);
  paint(pass, (width - pass.width) / 2, y + 16);
  y += band;
  const edge = 8.0;
  canvas.drawRect(
    Rect.fromLTWH(0, y, width, edge),
    Paint()..color = IcueBrandColors.prodSecondary,
  );
  y += edge + 56;

  final name = layout(invitee.name, 68, weight: FontWeight.w700);
  final nameHeight = name.height;
  paint(name, side, y);
  y += nameHeight + 6;
  final event = layout(invite.inviteType, 38, ink: muted);
  final eventHeight = event.height;
  paint(event, side, y);
  y += eventHeight + 48;

  // Event details, two to a row; one left alone gets the full width.
  const columnGap = 40.0;
  const column = (contentWidth - columnGap) / 2;
  final rows = _rows(invite);
  for (var row = 0; row < rows.length; row += 2) {
    final cells = rows.skip(row).take(2);
    final cellWidth = cells.length == 1 ? contentWidth : column;
    var rowHeight = 0.0;
    for (final (index, (label, value)) in cells.indexed) {
      final x = side + index * (column + columnGap);
      final heading = layout(label, 28, ink: muted, maxWidth: cellWidth);
      final text = layout(
        value,
        38,
        weight: FontWeight.w600,
        maxWidth: cellWidth,
      );
      final textTop = heading.height + 6;
      rowHeight = math.max(rowHeight, textTop + text.height);
      paint(heading, x, y);
      paint(text, x, y + textTop);
    }
    y += rowHeight + 36;
  }

  // Tear line.
  y += 20;
  final dash = Paint()
    ..color = const Color(0xFFCFCBDB)
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
  for (var x = side; x < width - side; x += 28) {
    canvas.drawLine(Offset(x, y), Offset(x + 12, y), dash);
  }
  y += 12;

  final codec = await ui.instantiateImageCodec(
    await IcueQrCode.toPng(invitee.passcode),
  );
  final qr = (await codec.getNextFrame()).image;
  codec.dispose();
  canvas.drawImage(qr, Offset((width - qr.width) / 2, y), Paint());
  y += qr.height;
  qr.dispose();

  centred(layout('Passcode', 28, ink: muted), gap: 2);
  centred(
    layout(
      invitee.passcode,
      76,
      weight: FontWeight.w700,
      ink: color,
      spacing: 12,
    ),
    gap: 16,
  );
  centred(layout('Show this QR code at the entrance', 30, ink: muted), gap: 56);

  // The pass is as tall as its content, so its white is drawn under it last.
  // Square and edge to edge: transparent corners turn black once re-encoded.
  final content = recorder.endRecording();
  final height = y;
  final cardRecorder = ui.PictureRecorder();
  Canvas(cardRecorder)
    ..drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = Colors.white,
    )
    ..drawPicture(content);

  final picture = cardRecorder.endRecording();
  final image = await picture.toImage(width.toInt(), height.ceil());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  content.dispose();
  picture.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}
