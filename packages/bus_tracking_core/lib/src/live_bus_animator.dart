import 'package:bus_tracking_core/src/bus_geometry.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

typedef _PendingUpdate = ({
  LatLng? busPosition,
  List<LatLng> polyline,
  bool hasNetwork,
  double speedKmh,
  Set<Marker> staticMarkers,
  Duration pollInterval,
});

/// Drives smooth polyline-following bus animation, corner-centred heading,
/// route-following dead reckoning, 2-poll offline debounce, pulse circle, and ~20 fps map
/// emission throttling. Shared by `parent_transport` and `icue_sdk`.
class LiveBusAnimator {
  LiveBusAnimator({required this.vsync}) {
    _glide =
        AnimationController(
            vsync: vsync,
            duration: const Duration(milliseconds: 4900),
          )
          ..addListener(_onGlideTick)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) _onGlideCompleted();
          });
  }

  final TickerProvider vsync;

  final ValueNotifier<Set<Marker>> markersNotifier = ValueNotifier(
    const <Marker>{},
  );
  final ValueNotifier<Set<Polyline>> polylinesNotifier = ValueNotifier(
    const <Polyline>{},
  );
  final ValueNotifier<Set<Circle>> circlesNotifier = ValueNotifier(
    const <Circle>{},
  );
  final ValueNotifier<LatLng?> cameraTargetNotifier = ValueNotifier(null);
  final ValueNotifier<bool> isOfflineNotifier = ValueNotifier(false);

  late final AnimationController _glide;

  BitmapDescriptor? _busIcon;
  BitmapDescriptor? _busOffIcon;
  _PendingUpdate? _pending;
  Duration _pollInterval = const Duration(seconds: 5);

  List<LatLng> _polylineCoords = const <LatLng>[];
  Set<Marker> _staticMarkersCache = const <Marker>{};
  bool _staticMarkersDirty = true;

  LatLng? _previousBusPosition;
  LatLng? _targetBusPosition;
  LatLng? _currentBusPosition;
  List<LatLng> _pathSegments = const <LatLng>[];
  double _totalPathDistance = 0;
  double _currentRotation = 0;
  // Recent drawn positions (newest last), about [_headingWindowMeters] long.
  final List<LatLng> _trail = <LatLng>[];
  int _lastNearestIndex = 0;
  int _animSegmentIndex = 0;
  double _animCumulativeDist = 0;
  int _lastAnimTickMicros = 0;

  // Dead reckoning along the route via vsync Ticker (up to 3 s).
  Ticker? _deadReckoningTicker;
  static const Duration _drMaxDuration = Duration(seconds: 3);
  double _lastSpeedMps = 0;
  bool _shouldDeadReckon = false;

  // 2-poll offline debounce (prevents icon/banner blink on a single hiccup).
  int _offlinePollCount = 0;
  bool _effectiveHasNetwork = true;

  // ~20 fps marker throttle & visual deduplication: low-end phones jank at
  // ~30 fps because each emit makes the native map redraw.
  static const int _mapUpdateThrottleMs = 50;
  static const double _rotDegsPerSec = 120;
  // The heading is the direction from this far behind the bus to this far
  // ahead of it, so a turn starts and ends this far either side of the corner.
  static const double _headingWindowMeters = 12;
  int _lastMarkerEmitMs = 0;
  int _lastCircleUpdateMs = 0;
  LatLng? _lastEmittedPos;
  double _lastEmittedRot = -1;
  bool _lastEmittedOnline = true;
  bool _disposed = false;

  LatLng? get currentBusPosition => _currentBusPosition;

  void updateIcons({
    required BitmapDescriptor bus,
    required BitmapDescriptor busOff,
  }) {
    _busIcon = bus;
    _busOffIcon = busOff;
    final pending = _pending;
    if (pending != null) {
      update(
        busPosition: pending.busPosition,
        polyline: pending.polyline,
        hasNetwork: pending.hasNetwork,
        speedKmh: pending.speedKmh,
        staticMarkers: pending.staticMarkers,
        pollInterval: pending.pollInterval,
      );
    }
  }

  void stopAnimations() {
    _glide.stop();
    _deadReckoningTicker?.stop();
  }

  void clear() {
    if (_disposed) return;
    _pending = null;
    stopAnimations();
    _offlinePollCount = 0;
    _effectiveHasNetwork = true;
    isOfflineNotifier.value = false;
    _previousBusPosition = null;
    _targetBusPosition = null;
    _currentBusPosition = null;
    _trail.clear();
    _polylineCoords = const <LatLng>[];
    _lastNearestIndex = 0;
    _staticMarkersCache = const <Marker>{};
    _staticMarkersDirty = true;
    _lastEmittedPos = null;
    _lastEmittedRot = -1;
    polylinesNotifier.value = const <Polyline>{};
    markersNotifier.value = const <Marker>{};
    circlesNotifier.value = const <Circle>{};
    cameraTargetNotifier.value = null;
  }

  void update({
    required LatLng? busPosition,
    required List<LatLng> polyline,
    required bool hasNetwork,
    required double speedKmh,
    required Set<Marker> staticMarkers,
    required Duration pollInterval,
  }) {
    if (_disposed) return;
    _pollInterval = pollInterval;
    _pending = (
      busPosition: busPosition,
      polyline: polyline,
      hasNetwork: hasNetwork,
      speedKmh: speedKmh,
      staticMarkers: staticMarkers,
      pollInterval: pollInterval,
    );

    _deadReckoningTicker?.stop();

    if (hasNetwork) {
      if (_offlinePollCount >= 2 && !_effectiveHasNetwork) {
        isOfflineNotifier.value = false;
      }
      _offlinePollCount = 0;
      _effectiveHasNetwork = true;
    } else {
      _offlinePollCount++;
      if (_offlinePollCount >= 2) {
        _effectiveHasNetwork = false;
        isOfflineNotifier.value = true;
      }
    }

    _updatePolyline(polyline);
    if (!setEquals(_staticMarkersCache, staticMarkers)) {
      _staticMarkersDirty = true;
    }
    _staticMarkersCache = staticMarkers;

    if (busPosition != null && _busIcon != null && _busOffIcon != null) {
      _updateAndAnimateBus(busPosition, polyline, speedKmh);
    } else {
      _flushBusMarker();
    }
  }

  void _updatePolyline(List<LatLng> points) {
    if (_polylineCoords.length == points.length &&
        (_polylineCoords.isEmpty || _polylineCoords.first == points.first)) {
      return;
    }
    _polylineCoords = points;
    _lastNearestIndex = 0;
    if (points.length < 2) {
      polylinesNotifier.value = const <Polyline>{};
      return;
    }
    polylinesNotifier.value = <Polyline>{
      Polyline(
        polylineId: const PolylineId('route_border'),
        points: points,
        width: 7,
        color: Colors.blue.shade800,
        geodesic: true,
      ),
      Polyline(
        polylineId: const PolylineId('route'),
        points: points,
        width: 4,
        color: Colors.blue.shade400,
        geodesic: true,
        zIndex: 1,
      ),
    };
  }

  void _updateAndAnimateBus(
    LatLng rawPos,
    List<LatLng> polyline,
    double speedKmh,
  ) {
    final savedIndex = _lastNearestIndex;
    final snap = RouteSnapping.snapToRoute(rawPos, polyline, _lastNearestIndex);
    _lastNearestIndex = snap.segmentIndex;
    final mappedPos = snap.snapped;

    // Initial placement.
    if (_previousBusPosition == null || _currentBusPosition == null) {
      _previousBusPosition = mappedPos;
      _currentBusPosition = mappedPos;
      _targetBusPosition = mappedPos;
      _currentRotation = snap.offRoute || polyline.length < 2
          ? 0
          : busRotation(
              polyline[snap.segmentIndex],
              polyline[snap.segmentIndex + 1],
            );
      _trail.clear();
      _pathSegments = <LatLng>[mappedPos, mappedPos];
      cameraTargetNotifier.value = mappedPos;
      _flushBusMarker();
      return;
    }

    final dist = distanceMeters(_currentBusPosition!, mappedPos);
    if (dist < 2.0) {
      _flushBusMarker();
      return;
    }

    // Dead reckoning ran past the new fix: wait for the bus instead of
    // driving it backwards.
    if (dist < 50.0 && _trail.length > 1) {
      final travelBearing = (_currentRotation + 270) % 360;
      final dirToNew = bearingDegrees(_currentBusPosition!, mappedPos);
      final angDiff = ((dirToNew - travelBearing + 540) % 360) - 180;
      if (angDiff.abs() > 100) {
        _flushBusMarker();
        return;
      }
    }

    _lastSpeedMps = speedKmh / 3.6;

    if (polyline.length < 2 || snap.offRoute) {
      _lastNearestIndex = savedIndex;
      _lastSpeedMps = 0;
      if (dist > 2) {
        _startLinearGlide(
          mappedPos,
          dist,
          duration: _glideDuration(),
          deadReckon: false,
        );
        cameraTargetNotifier.value = mappedPos;
      } else {
        _snapTo(mappedPos);
      }
      return;
    }

    // Build path segments along the polyline between current and target.
    final curSnap = RouteSnapping.snapToRoute(
      _currentBusPosition!,
      polyline,
      savedIndex,
    );
    final segments = <LatLng>[_currentBusPosition!];
    if (!curSnap.offRoute && curSnap.segmentIndex <= snap.segmentIndex) {
      for (var i = curSnap.segmentIndex + 1; i <= snap.segmentIndex; i++) {
        if (distanceMeters(segments.last, polyline[i]) > 2.0) {
          segments.add(polyline[i]);
        }
      }
    }
    if (segments.last != mappedPos) segments.add(mappedPos);

    var pathDist = 0.0;
    for (var i = 0; i < segments.length - 1; i++) {
      pathDist += distanceMeters(segments[i], segments[i + 1]);
    }

    // Flatten absurd polyline detours across overlapping loops.
    if (pathDist > dist * 3 + 100 || pathDist > 250) {
      _pathSegments = <LatLng>[_currentBusPosition!, mappedPos];
      _totalPathDistance = dist;
    } else {
      _pathSegments = segments;
      _totalPathDistance = pathDist;
    }

    if (dist > 1500) {
      _snapTo(mappedPos);
    } else if (dist > 500) {
      _startLinearGlide(
        mappedPos,
        dist,
        duration: const Duration(milliseconds: 800),
        deadReckon: false,
      );
      cameraTargetNotifier.value = mappedPos;
    } else if (_totalPathDistance > 2) {
      _previousBusPosition = _currentBusPosition;
      _targetBusPosition = mappedPos;
      _animSegmentIndex = 0;
      _animCumulativeDist = 0;
      _lastAnimTickMicros = 0;
      _shouldDeadReckon = true;
      _glide
        ..duration = _glideDuration()
        ..forward(from: 0);
      cameraTargetNotifier.value = mappedPos;
    } else {
      _currentBusPosition = mappedPos;
      _currentRotation = busRotation(_previousBusPosition!, mappedPos);
      _flushBusMarker();
    }
  }

  Duration _glideDuration() {
    final ms = (_pollInterval.inMilliseconds - 100).clamp(300, 10000);
    return Duration(milliseconds: ms);
  }

  void _startLinearGlide(
    LatLng target,
    double dist, {
    required Duration duration,
    required bool deadReckon,
  }) {
    _deadReckoningTicker?.stop();
    _previousBusPosition = _currentBusPosition;
    _targetBusPosition = target;
    _pathSegments = <LatLng>[_currentBusPosition!, target];
    _totalPathDistance = dist;
    _animSegmentIndex = 0;
    _animCumulativeDist = 0;
    _lastAnimTickMicros = 0;
    _shouldDeadReckon = deadReckon;
    _glide
      ..duration = duration
      ..forward(from: 0);
  }

  void _snapTo(LatLng target) {
    _previousBusPosition = target;
    _currentBusPosition = target;
    _targetBusPosition = target;
    _pathSegments = <LatLng>[target, target];
    _trail.clear();
    _shouldDeadReckon = false;
    cameraTargetNotifier.value = target;
    _flushBusMarker();
  }

  void _onGlideTick() {
    if (_disposed ||
        _previousBusPosition == null ||
        _targetBusPosition == null) {
      return;
    }
    _moveAlongPath(_totalPathDistance * _glide.value);
  }

  /// Places the bus [distance] metres along [_pathSegments] and turns it.
  void _moveAlongPath(double distance) {
    if (_pathSegments.length < 2) return;
    final nowMicros = DateTime.now().microsecondsSinceEpoch;
    final dtSecs = _lastAnimTickMicros == 0
        ? 1 / 60.0
        : (nowMicros - _lastAnimTickMicros) / 1e6;
    _lastAnimTickMicros = nowMicros;

    while (_animSegmentIndex < _pathSegments.length - 2) {
      final segDist = distanceMeters(
        _pathSegments[_animSegmentIndex],
        _pathSegments[_animSegmentIndex + 1],
      );
      if (_animCumulativeDist + segDist >= distance) break;
      _animCumulativeDist += segDist;
      _animSegmentIndex++;
    }
    final p1 = _pathSegments[_animSegmentIndex];
    final p2 = _pathSegments[_animSegmentIndex + 1];
    final segDist = distanceMeters(p1, p2);
    final segT = segDist > 0.1
        ? ((distance - _animCumulativeDist) / segDist).clamp(0.0, 1.0)
        : 1.0;
    final pos = interpolateLatLng(p1, p2, segT);
    _currentBusPosition = pos;
    _addToTrail(pos);

    final behind = pointAlong(_trail.reversed.toList(), _headingWindowMeters);
    final ahead = pointAlong(<LatLng>[
      pos,
      ..._pathSegments.skip(_animSegmentIndex + 1),
    ], _headingWindowMeters);
    if (distanceMeters(behind, ahead) > 2.0) {
      _currentRotation = _stepRotation(
        _currentRotation,
        busRotation(behind, ahead),
        _rotDegsPerSec * dtSecs,
      );
    }
    _emitBusMarkerThrottled();
  }

  void _addToTrail(LatLng pos) {
    if (_trail.isNotEmpty && distanceMeters(_trail.last, pos) < 0.5) return;
    _trail.add(pos);
    var length = 0.0;
    for (var i = _trail.length - 1; i > 0; i--) {
      length += distanceMeters(_trail[i], _trail[i - 1]);
      if (length >= _headingWindowMeters) {
        _trail.removeRange(0, i - 1);
        return;
      }
    }
  }

  double _stepRotation(double from, double to, double maxDelta) {
    var diff = to - from;
    if (diff > 180) diff -= 360;
    if (diff < -180) diff += 360;
    final r = (from + diff.clamp(-maxDelta, maxDelta)) % 360;
    return r < 0 ? r + 360 : r;
  }

  /// Keeps the bus moving along the route (not in a straight line, which
  /// left the road at corners) until the next fix, for at most
  /// [_drMaxDuration].
  void _onGlideCompleted() {
    final pos = _currentBusPosition;
    if (!_shouldDeadReckon || _lastSpeedMps < 0.5 || pos == null) return;
    final maxMeters = _lastSpeedMps * _drMaxDuration.inMilliseconds / 1000;
    final path = <LatLng>[pos];
    var length = 0.0;
    for (
      var i = _lastNearestIndex + 1;
      i < _polylineCoords.length && length < maxMeters;
      i++
    ) {
      length += distanceMeters(path.last, _polylineCoords[i]);
      path.add(_polylineCoords[i]);
    }
    if (path.length < 2) return;
    _pathSegments = path;
    _totalPathDistance = length;
    _animSegmentIndex = 0;
    _animCumulativeDist = 0;
    _lastAnimTickMicros = 0;
    _deadReckoningTicker?.dispose();
    _deadReckoningTicker = vsync.createTicker(_onDeadReckoningTick)..start();
  }

  void _onDeadReckoningTick(Duration elapsed) {
    if (_disposed || elapsed > _drMaxDuration || _currentBusPosition == null) {
      _deadReckoningTicker?.stop();
      return;
    }
    final travelled = _lastSpeedMps * elapsed.inMicroseconds / 1e6;
    _moveAlongPath(travelled.clamp(0.0, _totalPathDistance));
  }

  void _emitBusMarkerThrottled() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastMarkerEmitMs < _mapUpdateThrottleMs) return;
    _flushBusMarker();
  }

  void _flushBusMarker() {
    if (_disposed ||
        _currentBusPosition == null ||
        _busIcon == null ||
        _busOffIcon == null) {
      return;
    }
    final pos = _currentBusPosition!;
    final rot = _currentRotation;
    final online = _effectiveHasNetwork;
    if (!_staticMarkersDirty &&
        _lastEmittedPos != null &&
        _lastEmittedOnline == online &&
        (rot - _lastEmittedRot).abs() < 0.5 &&
        distanceMeters(pos, _lastEmittedPos!) < 0.3) {
      return;
    }
    _lastEmittedPos = pos;
    _lastEmittedRot = rot;
    _lastEmittedOnline = online;
    _staticMarkersDirty = false;
    _lastMarkerEmitMs = DateTime.now().millisecondsSinceEpoch;

    markersNotifier.value = <Marker>{
      ..._staticMarkersCache,
      Marker(
        markerId: const MarkerId('bus'),
        position: pos,
        icon: online ? _busIcon! : _busOffIcon!,
        anchor: const Offset(0.5, 0.5),
        rotation: rot,
        flat: true,
      ),
    };
    _updatePulseCircle();
  }

  void _updatePulseCircle() {
    if (_disposed || _currentBusPosition == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastCircleUpdateMs < 150) return;
    _lastCircleUpdateMs = now;
    // Pulse phase comes from the clock and advances only while the bus marker
    // moves, so a parked bus costs no frames or map redraws.
    final phase = (now % 2000) / 2000;
    circlesNotifier.value = <Circle>{
      Circle(
        circleId: const CircleId('bus_pulse'),
        center: _currentBusPosition!,
        radius: 30 * Curves.easeInOut.transform(phase),
        fillColor: Colors.blue.withValues(alpha: 0.15),
        strokeColor: Colors.blue.withValues(alpha: 0.3),
        strokeWidth: 2,
        zIndex: 5,
      ),
    };
  }

  void dispose() {
    _disposed = true;
    _deadReckoningTicker?.dispose();
    _glide.dispose();
    markersNotifier.dispose();
    polylinesNotifier.dispose();
    circlesNotifier.dispose();
    cameraTargetNotifier.dispose();
    isOfflineNotifier.dispose();
  }
}
