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
  const margin = 36.0; // around the ticket
  const side = margin + 64; // where the ticket's text starts
  const contentWidth = width - 2 * side;
  const muted = Color(0xFF6B6880);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  var y = margin;

  TextPainter layout(
    String text,
    double size, {
    FontWeight weight = FontWeight.w500,
    Color ink = IcueBrandColors.text,
    double spacing = 0,
    double maxWidth = contentWidth,
  }) => TextPainter(
    text: TextSpan(
      text: text,
      style: IcueFonts.textStyle(
        fontSize: size,
        fontWeight: weight,
        color: ink,
      ).copyWith(letterSpacing: spacing),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);

  void paint(TextPainter painter, double x, double top) {
    painter
      ..paint(canvas, Offset(x, top))
      ..dispose();
  }

  // Header: logo and school name.
  const tileHeight = 128.0;
  const logoPadding = 12.0;
  const logoGap = 32.0;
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
  // The tile takes the logo's shape, within limits that leave room for the name.
  const logoHeight = tileHeight - 2 * logoPadding;
  final ratio = crest == null ? 1.0 : crest.width / crest.height;
  final tileWidth = (logoHeight * ratio + 2 * logoPadding).clamp(96.0, 320.0);
  final title = layout(
    school.isEmpty ? 'Our School' : school,
    46,
    weight: FontWeight.w700,
    ink: Colors.white,
    maxWidth: contentWidth - tileWidth - logoGap,
  );
  final header = math.max(title.height, tileHeight) + 112;
  canvas.drawRect(Rect.fromLTWH(0, y, width, header), Paint()..color = color);
  final middle = y + header / 2;
  final tile = Rect.fromLTWH(
    side,
    middle - tileHeight / 2,
    tileWidth,
    tileHeight,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(tile, const Radius.circular(32)),
    Paint()..color = Colors.white,
  );
  if (crest != null) {
    // `contain` keeps the logo's ratio.
    paintImage(
      canvas: canvas,
      rect: tile.deflate(logoPadding),
      image: crest,
      fit: BoxFit.contain,
    );
    crest.dispose();
  } else {
    final icon = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(Icons.school_rounded.codePoint),
        style: TextStyle(
          fontFamily: Icons.school_rounded.fontFamily,
          fontSize: 84,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    paint(icon, tile.center.dx - icon.width / 2, middle - icon.height / 2);
  }
  paint(title, tile.right + logoGap, middle - title.height / 2);
  y += header;

  // Gold strip: what this is.
  final pass = layout('VISITOR PASS', 56, weight: FontWeight.w700, spacing: 4);
  final strip = pass.height + 48;
  canvas.drawRect(
    Rect.fromLTWH(0, y, width, strip),
    Paint()..color = IcueBrandColors.prodSecondary,
  );
  paint(pass, (width - pass.width) / 2, y + 24);
  y += strip + 56;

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

  // Tear line, between the two notches cut out of the ticket below.
  y += 20;
  final tear = y;
  final dash = Paint()
    ..color = const Color(0xFFCFCBDB)
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
  for (var x = side; x < width - side; x += 28) {
    canvas.drawLine(Offset(x, tear), Offset(x + 12, tear), dash);
  }
  y += 12;

  // Draws a centred line and moves down past it.
  void centred(TextPainter painter, {double gap = 0}) {
    final height = painter.height;
    paint(painter, (width - painter.width) / 2, y);
    y += height + gap;
  }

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

  // The ticket is as tall as its content, so its shape is cut out last.
  final content = recorder.endRecording();
  final height = y + margin;
  var ticket = Path()
    ..addRRect(
      RRect.fromLTRBR(
        margin,
        margin,
        width - margin,
        y,
        const Radius.circular(48),
      ),
    );
  for (final x in [margin, width - margin]) {
    ticket = Path.combine(
      PathOperation.difference,
      ticket,
      Path()..addOval(Rect.fromCircle(center: Offset(x, tear), radius: 32)),
    );
  }
  final cardRecorder = ui.PictureRecorder();
  Canvas(cardRecorder)
    ..drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = Colors.white,
    )
    ..drawPath(
      ticket.shift(const Offset(0, 8)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.2)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    )
    ..drawPath(ticket, Paint()..color = Colors.white)
    ..clipPath(ticket)
    ..drawPicture(content);

  final picture = cardRecorder.endRecording();
  final image = await picture.toImage(width.toInt(), height.ceil());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  content.dispose();
  picture.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}
