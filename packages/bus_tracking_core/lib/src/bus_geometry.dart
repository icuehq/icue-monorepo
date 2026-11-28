import 'dart:math';

import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Great-circle distance in metres; infinity when the result is not finite.
double distanceMeters(LatLng a, LatLng b) {
  const earthRadius = 6371000.0;
  final dLat = (b.latitude - a.latitude) * pi / 180;
  final dLng = (b.longitude - a.longitude) * pi / 180;
  final h =
      sin(dLat / 2) * sin(dLat / 2) +
      cos(a.latitude * pi / 180) *
          cos(b.latitude * pi / 180) *
          sin(dLng / 2) *
          sin(dLng / 2);
  final clamped = h.clamp(0.0, 1.0);
  final meters = earthRadius * 2 * atan2(sqrt(clamped), sqrt(1 - clamped));
  return meters.isFinite ? meters : double.infinity;
}

/// True geographic bearing from [from] to [to] in degrees [0, 360); 0 = north,
/// clockwise.
double bearingDegrees(LatLng from, LatLng to) {
  final lat1 = from.latitude * pi / 180;
  final lat2 = to.latitude * pi / 180;
  final dLng = (to.longitude - from.longitude) * pi / 180;
  final y = sin(dLng) * cos(lat2);
  final x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLng);
  return (atan2(y, x) * 180 / pi + 360) % 360;
}

/// Marker rotation in degrees [0, 360) for a bus driving from [start] to [end]
/// (the bus icon points right, hence the +90).
double busRotation(LatLng start, LatLng end) =>
    (bearingDegrees(start, end) + 90) % 360;

/// Rotates from [start] to [end] by fraction [t] along the shorter way round.
double interpolateRotation(double start, double end, double t) {
  var diff = end - start;
  if (diff > 180) diff -= 360;
  if (diff < -180) diff += 360;
  final result = (start + diff * t) % 360;
  return result < 0 ? result + 360 : result;
}

/// The point [meters] along [points] from its first point, or its last point
/// when the path is shorter.
LatLng pointAlong(List<LatLng> points, double meters) {
  var remaining = meters;
  for (var i = 0; i < points.length - 1; i++) {
    final d = distanceMeters(points[i], points[i + 1]);
    if (d >= remaining) {
      return d == 0
          ? points[i]
          : interpolateLatLng(points[i], points[i + 1], remaining / d);
    }
    remaining -= d;
  }
  return points.last;
}

LatLng interpolateLatLng(LatLng start, LatLng end, double t) => LatLng(
  start.latitude + (end.latitude - start.latitude) * t,
  start.longitude + (end.longitude - start.longitude) * t,
);

/// Projects [from] forward by [meters] along [bearingDeg] (dead reckoning on a
/// spherical earth).
LatLng extrapolate(LatLng from, double bearingDeg, double meters) {
  const earthRadius = 6371000.0;
  final d = meters / earthRadius;
  final b = bearingDeg * pi / 180;
  final lat1 = from.latitude * pi / 180;
  final lon1 = from.longitude * pi / 180;
  final lat2 = asin(sin(lat1) * cos(d) + cos(lat1) * sin(d) * cos(b));
  final lon2 =
      lon1 + atan2(sin(b) * sin(d) * cos(lat1), cos(d) - sin(lat1) * sin(lat2));
  return LatLng(lat2 * 180 / pi, lon2 * 180 / pi);
}

/// Snaps GPS fixes to the route polyline so the bus stays on the road.
/// Remembers the last match so each search starts near it.
class PolylineSnapper {
  int _lastIndex = 0;

  /// Distance above which a fix is considered off-route and left unsnapped.
  static const double offRouteMeters = 50;

  void reset() => _lastIndex = 0;

  LatLng snap(LatLng position, List<LatLng> polyline) {
    if (polyline.isEmpty) return position;
    var start = _lastIndex;
    if (start >= polyline.length) start = 0;

    var nearest = polyline[start];
    var best = double.infinity;
    var bestIndex = start;

    for (var i = start; i < polyline.length; i++) {
      final d = distanceMeters(position, polyline[i]);
      if (d < best) {
        best = d;
        nearest = polyline[i];
        bestIndex = i;
      } else if (d > best * 2) {
        break;
      }
    }
    for (var i = start - 1; i >= 0 && i >= start - 10; i--) {
      final d = distanceMeters(position, polyline[i]);
      if (d < best) {
        best = d;
        nearest = polyline[i];
        bestIndex = i;
      }
    }
    _lastIndex = bestIndex;
    return best > offRouteMeters ? position : nearest;
  }
}

/// Adaptive poll interval: 10 s when stopped, 3 s within 500 m of
/// [studentStop], 5 s otherwise.
Duration adaptivePollInterval({
  required num speedKmh,
  LatLng? bus,
  LatLng? studentStop,
}) {
  if (speedKmh.round() == 0) return const Duration(seconds: 10);
  if (bus != null &&
      studentStop != null &&
      distanceMeters(bus, studentStop) < 500) {
    return const Duration(seconds: 3);
  }
  return const Duration(seconds: 5);
}

/// Segment-level polyline projection and snapping with loop-index penalty.
abstract final class RouteSnapping {
  static const double offRouteThresholdMeters = 80;

  /// Projects [point] onto segment `[a, b]` and returns the closest point on the
  /// segment plus its distance in metres.
  static ({LatLng point, double distance}) projectOntoSegment(
    LatLng point,
    LatLng a,
    LatLng b,
  ) {
    final l2 =
        pow(b.latitude - a.latitude, 2).toDouble() +
        pow(b.longitude - a.longitude, 2).toDouble();
    var t = 0.0;
    if (l2 != 0.0) {
      t =
          ((point.latitude - a.latitude) * (b.latitude - a.latitude) +
              (point.longitude - a.longitude) * (b.longitude - a.longitude)) /
          l2;
      t = t.clamp(0.0, 1.0);
    }
    final proj = LatLng(
      a.latitude + t * (b.latitude - a.latitude),
      a.longitude + t * (b.longitude - a.longitude),
    );
    return (point: proj, distance: distanceMeters(point, proj));
  }

  /// Snaps [position] to the nearest segment of [polyline] near [anchorIndex]
  /// (falling back to the full route when > [offRouteThresholdMeters]).
  /// Off-route fixes keep [anchorIndex] so future searches stay anchored.
  static ({LatLng snapped, int segmentIndex, bool offRoute}) snapToRoute(
    LatLng position,
    List<LatLng> polyline,
    int anchorIndex,
  ) {
    if (polyline.isEmpty) {
      return (snapped: position, segmentIndex: 0, offRoute: true);
    }
    if (polyline.length == 1) {
      final d = distanceMeters(position, polyline.first);
      final off = d > offRouteThresholdMeters;
      return (
        snapped: off ? position : polyline.first,
        segmentIndex: 0,
        offRoute: off,
      );
    }

    final startIndex = (anchorIndex - 5).clamp(0, polyline.length - 2);
    final searchEnd = (anchorIndex + 60).clamp(0, polyline.length - 1);

    var bestPoint = polyline[startIndex];
    var minAdjusted = double.infinity;
    var bestReal = double.infinity;
    var bestIndex = startIndex;

    void check(int i, bool fallback) {
      final res = projectOntoSegment(position, polyline[i], polyline[i + 1]);
      // Index penalty keeps the bus on its current branch across overlapping loops.
      final penalty = fallback
          ? (i - anchorIndex).abs() * 0.001
          : (i - anchorIndex).abs() * 0.5;
      final adjusted = res.distance + penalty;
      if (adjusted < minAdjusted) {
        minAdjusted = adjusted;
        bestReal = res.distance;
        bestPoint = res.point;
        bestIndex = i;
      }
    }

    for (var i = startIndex; i < searchEnd; i++) {
      check(i, false);
    }

    if (bestReal > offRouteThresholdMeters) {
      final localBestReal = bestReal;
      final localBestIndex = bestIndex;
      final localBestPoint = bestPoint;
      minAdjusted = double.infinity;
      bestReal = double.infinity;
      for (var i = 0; i < polyline.length - 1; i++) {
        if (i >= startIndex && i < searchEnd) continue;
        check(i, true);
      }
      if (bestReal > localBestReal) {
        bestReal = localBestReal;
        bestIndex = localBestIndex;
        bestPoint = localBestPoint;
      }
    }

    final offRoute = bestReal > offRouteThresholdMeters;
    return (
      snapped: offRoute ? position : bestPoint,
      segmentIndex: offRoute ? anchorIndex : bestIndex,
      offRoute: offRoute,
    );
  }
}
