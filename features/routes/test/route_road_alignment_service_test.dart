import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/routes.dart';

void main() {
  group('RouteRoadAlignmentService', () {
    late RouteRoadAlignmentService service;

    setUp(() {
      service = RouteRoadAlignmentService();
    });

    test('distanceMeters calculates valid spherical distance', () {
      // ~1.11 km between 1 degree of latitude
      const p1 = RouteLatLng(17.4300, 78.3400);
      const p2 = RouteLatLng(17.4400, 78.3400);

      final distance = RouteRoadAlignmentService.distanceMeters(p1, p2);
      expect(distance, closeTo(1112.0, 10.0));
    });

    test(
      'sanitizeCoordinates removes points within 10 meters and invalid coords',
      () {
        final points = [
          const RouteLatLng(17.430000, 78.340000),
          const RouteLatLng(
            17.430010,
            78.340010,
          ), // ~1.5m away -> should be dropped
          const RouteLatLng(0.0, 0.0), // invalid -> dropped
          const RouteLatLng(17.430200, 78.340200), // ~30m away -> kept
          const RouteLatLng(95.0, 78.0), // out of bounds -> dropped
        ];

        final sanitized = service.sanitizeCoordinates(points);
        expect(sanitized.length, equals(2));
        expect(
          sanitized.first,
          equals(const RouteLatLng(17.430000, 78.340000)),
        );
        expect(sanitized.last, equals(const RouteLatLng(17.430200, 78.340200)));
      },
    );

    test('simplifyRDP downsamples collinear points', () {
      // Straight line with 10 intermediate points, then a sharp 90-degree corner
      final straightLine = [
        const RouteLatLng(17.400, 78.300),
        const RouteLatLng(17.401, 78.300),
        const RouteLatLng(17.402, 78.300),
        const RouteLatLng(17.403, 78.300),
        const RouteLatLng(17.404, 78.300),
        const RouteLatLng(17.405, 78.300), // corner
        const RouteLatLng(17.405, 78.305), // right turn
      ];

      final simplified = service.simplifyRDP(straightLine, epsilon: 5.0);
      // Intermediate collinear points should be eliminated, preserving start, corner, and end
      expect(simplified.length, equals(3));
      expect(simplified[0], equals(const RouteLatLng(17.400, 78.300)));
      expect(simplified[1], equals(const RouteLatLng(17.405, 78.300)));
      expect(simplified[2], equals(const RouteLatLng(17.405, 78.305)));
    });

    test('encodePolyline and decodePolyline roundtrip', () {
      final original = [
        const RouteLatLng(38.5, -120.2),
        const RouteLatLng(40.7, -120.95),
        const RouteLatLng(43.252, -126.453),
      ];

      final encoded = RouteRoadAlignmentService.encodePolyline(original);
      expect(encoded, isNotEmpty);

      final decoded = RouteRoadAlignmentService.decodePolyline(encoded);
      expect(decoded.length, equals(original.length));
      for (int i = 0; i < original.length; i++) {
        expect(decoded[i].latitude, closeTo(original[i].latitude, 1e-4));
        expect(decoded[i].longitude, closeTo(original[i].longitude, 1e-4));
      }
    });

    test('snapToRoads handles empty or single points gracefully', () async {
      final points = [const RouteLatLng(17.400, 78.300)];
      final result = await service.snapToRoads(points);
      expect(result, equals(points));
    });

    test('snapToRoads fails clearly without an API key', () {
      expect(
        service.snapToRoads(const [
          RouteLatLng(17.400, 78.300),
          RouteLatLng(17.405, 78.300),
        ], apiKey: ''),
        throwsA(isA<RoadsApiException>()),
      );
    });

    test('snapToRoads parses API response correctly', () async {
      final mockDio = Dio();
      mockDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            return handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'snappedPoints': [
                    {
                      'location': {'latitude': 17.4001, 'longitude': 78.3001},
                      'originalIndex': 0,
                    },
                    {
                      'location': {'latitude': 17.4051, 'longitude': 78.3002},
                      'originalIndex': 1,
                    },
                  ],
                },
              ),
            );
          },
        ),
      );

      final customService = RouteRoadAlignmentService.withDio(mockDio);
      final snapped = await customService.snapToRoads([
        const RouteLatLng(17.400, 78.300),
        const RouteLatLng(17.405, 78.300),
      ], apiKey: 'test-key');

      expect(snapped.length, equals(2));
      expect(snapped.first.latitude, equals(17.4001));
      expect(snapped.last.latitude, equals(17.4051));
    });
  });
}
