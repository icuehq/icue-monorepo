import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Decodes [assetKey] once at its drawn size ([height] logical pixels).
///
/// The map plugins rebuild a marker's icon on every position update; an
/// `BitmapDescriptor.asset(height: ...)` icon is re-decoded and rescaled from
/// the full-size file each time (~30×/s while the bus glides), which janks
/// low-end phones. Pre-sized bytes decode tiny and skip the rescale.
Future<BitmapDescriptor> busMarkerIcon(
  String assetKey, {
  required double height,
}) async {
  final pixelRatio =
      ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 1;
  final data = await rootBundle.load(assetKey);
  final codec = await ui.instantiateImageCodec(
    data.buffer.asUint8List(),
    targetHeight: (height * pixelRatio).round(),
  );
  final frame = await codec.getNextFrame();
  final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
  frame.image.dispose();
  codec.dispose();
  return BitmapDescriptor.bytes(
    png!.buffer.asUint8List(),
    imagePixelRatio: pixelRatio,
  );
}
