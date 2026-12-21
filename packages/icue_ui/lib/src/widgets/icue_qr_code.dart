import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// QR code for [data], on white with a margin so that it scans on any
/// background.
class IcueQrCode extends StatelessWidget {
  const IcueQrCode({required this.data, this.size, super.key});

  final String data;

  /// Side length; fills the available space when null.
  final double? size;

  /// The same code as a PNG, for sharing or saving.
  static Future<Uint8List> toPng(String data) async {
    const size = 600.0;
    const margin = 48.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRect(
        const Rect.fromLTWH(0, 0, size, size),
        Paint()..color = Colors.white,
      )
      ..translate(margin, margin);
    QrPainter(
      data: data,
      version: QrVersions.auto,
      gapless: true,
    ).paint(canvas, const Size.square(size - 2 * margin));
    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) => QrImageView(
    data: data,
    size: size,
    padding: const EdgeInsets.all(20),
    backgroundColor: Colors.white,
  );
}
