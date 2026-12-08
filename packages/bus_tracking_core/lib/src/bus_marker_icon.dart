import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Loads a bus marker icon from [assetName], which must ship pre-sized
/// density variants (`1.5x/`, `2.0x/`, `3.0x/`, `4.0x/`) drawn at the
/// marker's on-screen size.
///
/// The map plugins re-send the icon with every position update. On Android,
/// a scaled or byte icon becomes a new bitmap each time, which the map must
/// re-upload and can skip drawing for a few frames (the bus blinks on slow
/// phones). Unscaled, the plugin passes only the asset name, so the map
/// reuses one image. iOS keeps scaling on: without it, iOS draws the variant
/// at its pixel size in points.
Future<BitmapDescriptor> busMarkerIcon(String assetName) =>
    BitmapDescriptor.asset(
      ImageConfiguration(
        devicePixelRatio:
            ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 1,
      ),
      assetName,
      bitmapScaling: defaultTargetPlatform == TargetPlatform.android
          ? MapBitmapScaling.none
          : MapBitmapScaling.auto,
    );
