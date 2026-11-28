import 'package:bus_tracking_core/bus_tracking_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

void main() {
  test('distance of one degree of latitude is about 111 km', () {
    final d = distanceMeters(const LatLng(0, 0), const LatLng(1, 0));
    expect(d, closeTo(111195, 200));
  });

  test('distance of identical points is zero', () {
    const p = LatLng(17.4065, 78.4772);
    expect(distanceMeters(p, p), 0);
  });

  test('bearing is 0 going north and 90 going east', () {
    const origin = LatLng(17.4, 78.4);
    expect(bearingDegrees(origin, const LatLng(17.41, 78.4)), closeTo(0, 0.5));
    expect(bearingDegrees(origin, const LatLng(17.4, 78.41)), closeTo(90, 0.5));
  });

  test('bus icon rotation is the bearing plus 90', () {
    const origin = LatLng(17.4, 78.4);
    expect(busRotation(origin, const LatLng(17.41, 78.4)), closeTo(90, 0.5));
  });

  test('rotation takes the short way round 0/360', () {
    expect(interpolateRotation(350, 10, 0.5), closeTo(0, 0.001));
    expect(interpolateRotation(10, 350, 0.5), closeTo(0, 0.001));
  });

  test('interpolateLatLng halves the distance at t=0.5', () {
    final mid = interpolateLatLng(
      const LatLng(10, 20),
      const LatLng(20, 40),
      0.5,
    );
    expect(mid, const LatLng(15, 30));
  });

  test('extrapolate moves 100 m north', () {
    const start = LatLng(17.4, 78.4);
    final next = extrapolate(start, 0, 100);
    expect(distanceMeters(start, next), closeTo(100, 0.5));
    expect(next.longitude, closeTo(start.longitude, 1e-6));
  });

  test('snapper snaps near fixes and leaves far ones alone', () {
    const line = [LatLng(0, 0), LatLng(0, 0.0005), LatLng(0, 0.001)];
    final snapper = PolylineSnapper();
    const near = LatLng(0.00001, 0.00051);
    expect(snapper.snap(near, line), line[1]);
    const far = LatLng(0.01, 0.0005);
    expect(snapper.snap(far, line), far);
    expect(snapper.snap(const LatLng(5, 5), const []), const LatLng(5, 5));
  });

  test('adaptivePollInterval returns 10s stopped, 3s near stop, 5s normal', () {
    expect(adaptivePollInterval(speedKmh: 0), const Duration(seconds: 10));
    expect(
      adaptivePollInterval(
        speedKmh: 25,
        bus: const LatLng(12.305, 77.405),
        studentStop: const LatLng(12.306, 77.406),
      ),
      const Duration(seconds: 3),
    );
    expect(
      adaptivePollInterval(
        speedKmh: 25,
        bus: const LatLng(12.5, 77.5),
        studentStop: const LatLng(12.306, 77.406),
      ),
      const Duration(seconds: 5),
    );
  });

  test(
    'RouteSnapping projects onto segment midpoint and keeps anchor off-route',
    () {
      const line = [LatLng(0, 0), LatLng(0, 0.001), LatLng(0, 0.002)];
      final onRoute = RouteSnapping.snapToRoute(
        const LatLng(0.0001, 0.0005),
        line,
        0,
      );
      expect(onRoute.offRoute, isFalse);
      expect(onRoute.snapped.latitude, closeTo(0, 1e-6));
      expect(onRoute.snapped.longitude, closeTo(0.0005, 1e-6));

      final offRoute = RouteSnapping.snapToRoute(
        const LatLng(0.01, 0.0015),
        line,
        0,
      );
      expect(offRoute.offRoute, isTrue);
      expect(offRoute.segmentIndex, 0);
      expect(offRoute.snapped, const LatLng(0.01, 0.0015));
    },
  );

  group('pointAlong', () {
    // 0.0001° of latitude is about 11.1 m.
    const corner = LatLng(17.4001, 78.4);
    const path = [LatLng(17.4, 78.4), corner, LatLng(17.4001, 78.4002)];

    test('walks past a vertex onto the next segment', () {
      final p = pointAlong(path, 11.1 + 5);
      expect(p.latitude, closeTo(corner.latitude, 1e-7));
      expect(distanceMeters(corner, p), closeTo(5, 0.2));
    });

    test('clamps to the last point when the path is short', () {
      expect(pointAlong(path, 1000), path.last);
    });

    test('a window centred on a right-angle corner heads diagonally', () {
      // Bus at the corner, having come north and about to turn east.
      final behind = pointAlong(path.sublist(0, 2).reversed.toList(), 10);
      final ahead = pointAlong(path.sublist(1), 10);
      expect(bearingDegrees(behind, ahead), closeTo(45, 1));
    });
  });
}
