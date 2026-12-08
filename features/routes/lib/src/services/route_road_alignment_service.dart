import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

/// Coordinate representation for route processing without depending on external map plugins.
@immutable
class RouteLatLng {
  const RouteLatLng(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  List<double> toList() => [latitude, longitude];

  @override
  String toString() => '$latitude,$longitude';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RouteLatLng &&
          runtimeType == other.runtimeType &&
          (latitude - other.latitude).abs() < 1e-7 &&
          (longitude - other.longitude).abs() < 1e-7;

  @override
  int get hashCode =>
      Object.hash((latitude * 1e5).round(), (longitude * 1e5).round());
}

/// Statistics detailing the reduction and alignment of route coordinates.
@immutable
class AlignmentSummary {
  const AlignmentSummary({
    required this.rawCount,
    required this.sanitizedCount,
    required this.simplifiedCount,
    required this.snappedCount,
    required this.encodedPolyline,
    required this.snappedCoordinates,
  });

  final int rawCount;
  final int sanitizedCount;
  final int simplifiedCount;
  final int snappedCount;
  final String encodedPolyline;
  final List<RouteLatLng> snappedCoordinates;

  double get reductionPercentage =>
      rawCount == 0 ? 0.0 : ((rawCount - simplifiedCount) / rawCount) * 100;
}

/// A Google Roads failure, with a message a school user can act on.
class RoadsApiException implements Exception {
  const RoadsApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

@lazySingleton
class RouteRoadAlignmentService {
  RouteRoadAlignmentService() : _dio = Dio();
  RouteRoadAlignmentService.withDio(this._dio);

  final Dio _dio;

  /// Google Roads API key from `--dart-define-from-file=env.json`
  /// (`GOOGLE_ROADS_API_KEY`, see `apps/portal/README.md`).
  /// Never commit it; empty when the build was not given one.
  static const String defaultRoadsApiKey = String.fromEnvironment(
    'GOOGLE_ROADS_API_KEY',
  );

  /// Great-circle distance in meters between two coordinates.
  static double distanceMeters(RouteLatLng a, RouteLatLng b) {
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

  /// 1. Filters duplicate fixes (< [minDistanceMeters]) and invalid GPS readings.
  List<RouteLatLng> sanitizeCoordinates(
    List<RouteLatLng> raw, {
    double minDistanceMeters = 10.0,
  }) {
    if (raw.isEmpty) return const [];
    final sanitized = <RouteLatLng>[];

    for (final point in raw) {
      if (!point.latitude.isFinite || !point.longitude.isFinite) continue;
      if (point.latitude < -90.0 || point.latitude > 90.0) continue;
      if (point.longitude < -180.0 || point.longitude > 180.0) continue;
      if (point.latitude == 0.0 && point.longitude == 0.0) continue;

      if (sanitized.isEmpty) {
        sanitized.add(point);
      } else {
        final dist = distanceMeters(sanitized.last, point);
        if (dist >= minDistanceMeters) {
          sanitized.add(point);
        }
      }
    }
    return sanitized;
  }

  /// 2. Ramer-Douglas-Peucker (RDP) algorithm to downsample straight stretches.
  List<RouteLatLng> simplifyRDP(
    List<RouteLatLng> points, {
    double epsilon = 8.0,
  }) {
    if (points.length <= 2) return points;

    double maxDistance = 0.0;
    int index = 0;
    final start = points.first;
    final end = points.last;

    for (int i = 1; i < points.length - 1; i++) {
      final d = _perpendicularDistance(points[i], start, end);
      if (d > maxDistance) {
        index = i;
        maxDistance = d;
      }
    }

    if (maxDistance > epsilon) {
      final left = simplifyRDP(points.sublist(0, index + 1), epsilon: epsilon);
      final right = simplifyRDP(
        points.sublist(index, points.length),
        epsilon: epsilon,
      );
      return [...left.sublist(0, left.length - 1), ...right];
    } else {
      return [start, end];
    }
  }

  /// Distance from [p] to segment [a]-[b] in meters.
  double _perpendicularDistance(RouteLatLng p, RouteLatLng a, RouteLatLng b) {
    final segmentLength = distanceMeters(a, b);
    if (segmentLength == 0.0) return distanceMeters(p, a);

    // Cross product area formula projected to meters
    final cosLat = cos(a.latitude * pi / 180);
    final x0 = p.longitude * cosLat;
    final y0 = p.latitude;
    final x1 = a.longitude * cosLat;
    final y1 = a.latitude;
    final x2 = b.longitude * cosLat;
    final y2 = b.latitude;

    final num = ((y2 - y1) * x0 - (x2 - x1) * y0 + x2 * y1 - y2 * x1).abs();
    final den = sqrt(pow(y2 - y1, 2) + pow(x2 - x1, 2));
    if (den == 0.0) return distanceMeters(p, a);

    const degreesToMeters = 111319.9;
    return (num / den) * degreesToMeters;
  }

  /// 3. Batches points to Google Roads API (`snapToRoads`) with 1-point overlap.
  Future<List<RouteLatLng>> snapToRoads(
    List<RouteLatLng> points, {
    String? apiKey,
    void Function(int currentBatch, int totalBatches)? onProgress,
  }) async {
    if (points.length < 2) return points;
    final key = apiKey ?? defaultRoadsApiKey;
    if (key.isEmpty) {
      throw const RoadsApiException(
        'Road alignment is not set up in this build (no Google Roads API '
        'key). Please contact support.',
      );
    }
    const maxBatchSize = 100;

    final chunks = <List<RouteLatLng>>[];
    for (int i = 0; i < points.length; i += maxBatchSize - 1) {
      final end = min(i + maxBatchSize, points.length);
      chunks.add(points.sublist(i, end));
      if (end == points.length) break;
    }

    final snappedResult = <RouteLatLng>[];

    for (int b = 0; b < chunks.length; b++) {
      onProgress?.call(b + 1, chunks.length);
      final chunk = chunks[b];
      final pathParam = chunk
          .map((p) => '${p.latitude},${p.longitude}')
          .join('|');

      final Response<Map<String, dynamic>> response;
      try {
        response = await _dio.get<Map<String, dynamic>>(
          'https://roads.googleapis.com/v1/snapToRoads',
          queryParameters: {
            'path': pathParam,
            'interpolate': 'true',
            'key': key,
          },
        );
        // errors:ok rethrown as RoadsApiException; the provider reports it.
      } on DioException catch (error) {
        final status = error.response?.statusCode;
        throw RoadsApiException(
          status == 400 || status == 403
              ? 'Google rejected the Roads API key. Check that the key is '
                    'valid and the Roads API is enabled for it.'
              : 'Could not reach Google Roads. Check the connection and '
                    'try again.',
        );
      }

      final data = response.data;
      final pointsList = data?['snappedPoints'] as List<dynamic>? ?? const [];
      final batchPoints = <RouteLatLng>[];

      for (final item in pointsList) {
        if (item is Map<String, dynamic>) {
          final loc = item['location'] as Map<String, dynamic>?;
          if (loc != null) {
            final lat = (loc['latitude'] as num?)?.toDouble();
            final lng = (loc['longitude'] as num?)?.toDouble();
            if (lat != null && lng != null) {
              batchPoints.add(RouteLatLng(lat, lng));
            }
          }
        }
      }

      if (batchPoints.isEmpty) {
        // Fallback to the un-snapped chunk if API returns empty
        batchPoints.addAll(chunk);
      }

      if (snappedResult.isEmpty) {
        snappedResult.addAll(batchPoints);
      } else {
        // Skip duplicate boundary point from the overlapping batch
        final startIndex =
            (batchPoints.isNotEmpty &&
                distanceMeters(snappedResult.last, batchPoints.first) < 2.0)
            ? 1
            : 0;
        if (startIndex < batchPoints.length) {
          snappedResult.addAll(batchPoints.sublist(startIndex));
        }
      }
    }

    return snappedResult;
  }

  /// Encodes coordinates into standard Google Encoded Polyline format.
  static String encodePolyline(List<RouteLatLng> coordinates) {
    final buffer = StringBuffer();
    int lastLat = 0;
    int lastLng = 0;

    for (final point in coordinates) {
      final lat = (point.latitude * 1e5).round();
      final lng = (point.longitude * 1e5).round();

      _encodeValue(lat - lastLat, buffer);
      _encodeValue(lng - lastLng, buffer);

      lastLat = lat;
      lastLng = lng;
    }

    return buffer.toString();
  }

  static void _encodeValue(int value, StringBuffer buffer) {
    int v = value < 0 ? ~(value << 1) : (value << 1);
    while (v >= 0x20) {
      buffer.writeCharCode((0x20 | (v & 0x1f)) + 63);
      v >>= 5;
    }
    buffer.writeCharCode(v + 63);
  }

  /// Decodes standard Google Encoded Polyline into coordinates.
  static List<RouteLatLng> decodePolyline(String encoded) {
    final points = <RouteLatLng>[];
    int index = 0;
    int lat = 0;
    int lng = 0;
    final len = encoded.length;

    while (index < len) {
      int b = 0;
      int shift = 0;
      int result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final dLat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dLat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final dLng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dLng;

      points.add(RouteLatLng(lat / 1e5, lng / 1e5));
    }
    return points;
  }

  /// Executes the complete pipeline: sanitize -> RDP simplify -> snapToRoads -> encode.
  Future<AlignmentSummary> processRoute({
    required List<RouteLatLng> rawCoordinates,
    String? apiKey,
    void Function(int currentBatch, int totalBatches)? onProgress,
  }) async {
    final sanitized = sanitizeCoordinates(rawCoordinates);
    final simplified = simplifyRDP(sanitized);
    final snapped = await snapToRoads(
      simplified,
      apiKey: apiKey,
      onProgress: onProgress,
    );
    final encoded = encodePolyline(snapped);

    return AlignmentSummary(
      rawCount: rawCoordinates.length,
      sanitizedCount: sanitized.length,
      simplifiedCount: simplified.length,
      snappedCount: snapped.length,
      encodedPolyline: encoded,
      snappedCoordinates: snapped,
    );
  }
}
