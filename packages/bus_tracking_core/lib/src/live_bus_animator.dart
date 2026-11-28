import 'package:bus_tracking_core/src/bus_geometry.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

typedef _PendingUpdate = ({
  LatLng? busPosition,
  List<LatLng> polyline,
  bool hasNetwork,
  double speedKmh,
  Set<Marker> staticMarkers,
  Duration pollInterval,
});

/// Drives smooth polyline-following bus animation, 60 m look-ahead bearing,
/// dead reckoning, 2-poll offline debounce, pulse circle, and ~30 fps map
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

    _pulse =
        AnimationController(vsync: vsync, duration: const Duration(seconds: 2))
          ..addListener(() {
            if (!_glide.isAnimating) _updatePulseCircle();
          });
    _pulseRadius = Tween<double>(
      begin: 0,
      end: 30,
    ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut));
    _pulse.repeat();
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
  late final AnimationController _pulse;
  late final Animation<double> _pulseRadius;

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
  double _smoothedTargetRotation = 0;
  int _lastNearestIndex = 0;
  int _animSegmentIndex = 0;
  double _animCumulativeDist = 0;
  int _lastAnimTickMicros = 0;

  // Dead reckoning via vsync Ticker (frame-synchronized, up to 3 s).
  Ticker? _deadReckoningTicker;
  double _drLastElapsedSecs = 0;
  static const Duration _drMaxDuration = Duration(seconds: 3);
  double _lastBearingDeg = 0;
  double _lastSpeedMps = 0;
  bool _shouldDeadReckon = false;

  // 2-poll offline debounce (prevents icon/banner blink on a single hiccup).
  int _offlinePollCount = 0;
  bool _effectiveHasNetwork = true;

  // ~30 fps marker throttle & visual deduplication.
  static const int _mapUpdateThrottleMs = 33;
  static const double _rotDegsPerSec = 200;
  static const double _lookAheadMeters = 60;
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
      _currentRotation = 0;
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

    // Smoothly pull back if dead reckoning overshot the new fix.
    if (dist < 20.0 && _lastBearingDeg != 0) {
      final dirToNew = bearingDegrees(_currentBusPosition!, mappedPos);
      final angDiff = ((dirToNew - _lastBearingDeg + 540) % 360) - 180;
      if (angDiff.abs() > 100) {
        _startLinearGlide(
          mappedPos,
          dist,
          duration: const Duration(milliseconds: 300),
          deadReckon: false,
        );
        return;
      }
    }

    _lastBearingDeg = bearingDegrees(_currentBusPosition!, mappedPos);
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
      _smoothedTargetRotation = _currentRotation;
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
    _smoothedTargetRotation = _currentRotation;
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
    final nowMicros = DateTime.now().microsecondsSinceEpoch;
    final dtSecs = _lastAnimTickMicros == 0
        ? 1 / 60.0
        : (nowMicros - _lastAnimTickMicros) / 1e6;
    _lastAnimTickMicros = nowMicros;
    final maxRotDelta = _rotDegsPerSec * dtSecs;

    final t = _glide.value;
    if (_pathSegments.length <= 1) {
      _currentBusPosition = interpolateLatLng(
        _previousBusPosition!,
        _targetBusPosition!,
        t,
      );
    } else {
      final targetDistance = _totalPathDistance * t;
      while (_animSegmentIndex < _pathSegments.length - 2) {
        final segDist = distanceMeters(
          _pathSegments[_animSegmentIndex],
          _pathSegments[_animSegmentIndex + 1],
        );
        if (_animCumulativeDist + segDist >= targetDistance) break;
        _animCumulativeDist += segDist;
        _animSegmentIndex++;
      }
      final p1 = _pathSegments[_animSegmentIndex];
      final p2 = _pathSegments[_animSegmentIndex + 1];
      final segDist = distanceMeters(p1, p2);
      final segT = segDist > 0.1
          ? ((targetDistance - _animCumulativeDist) / segDist).clamp(0.0, 1.0)
          : 1.0;
      _currentBusPosition = interpolateLatLng(p1, p2, segT);

      final lookAheadPt = _lookAheadPoint(_lookAheadMeters);
      if (lookAheadPt != null &&
          distanceMeters(_currentBusPosition!, lookAheadPt) > 2.0) {
        final rawRot = busRotation(_currentBusPosition!, lookAheadPt);
        var diff = rawRot - _smoothedTargetRotation;
        if (diff > 180) diff -= 360;
        if (diff < -180) diff += 360;
        _smoothedTargetRotation =
            (_smoothedTargetRotation + diff * 0.2 + 360) % 360;
        _currentRotation = _stepRotation(
          _currentRotation,
          _smoothedTargetRotation,
          maxRotDelta,
        );
      }
    }
    _emitBusMarkerThrottled();
  }

  LatLng? _lookAheadPoint(double distMeters) {
    final pos = _currentBusPosition;
    if (pos == null || _pathSegments.length < 2) return null;
    var remaining = distMeters;
    for (var i = _animSegmentIndex; i < _pathSegments.length - 1; i++) {
      final p1 = i == _animSegmentIndex ? pos : _pathSegments[i];
      final p2 = _pathSegments[i + 1];
      final d = distanceMeters(p1, p2);
      if (d >= remaining) {
        return interpolateLatLng(p1, p2, remaining / d);
      }
      remaining -= d;
    }
    return _pathSegments.last;
  }

  double _stepRotation(double from, double to, double maxDelta) {
    var diff = to - from;
    if (diff > 180) diff -= 360;
    if (diff < -180) diff += 360;
    final r = (from + diff.clamp(-maxDelta, maxDelta)) % 360;
    return r < 0 ? r + 360 : r;
  }

  void _onGlideCompleted() {
    if (!_shouldDeadReckon || _lastSpeedMps < 0.5) return;
    _deadReckoningTicker?.dispose();
    _drLastElapsedSecs = 0;
    _deadReckoningTicker = vsync.createTicker(_onDeadReckoningTick)..start();
  }

  void _onDeadReckoningTick(Duration elapsed) {
    if (_disposed || elapsed > _drMaxDuration || _currentBusPosition == null) {
      _deadReckoningTicker?.stop();
      return;
    }
    final totalSecs = elapsed.inMicroseconds / 1e6;
    final dtSecs = totalSecs - _drLastElapsedSecs;
    _drLastElapsedSecs = totalSecs;
    final step = _lastSpeedMps * dtSecs;
    if (step < 0.02) return;
    _currentBusPosition = extrapolate(
      _currentBusPosition!,
      _lastBearingDeg,
      step,
    );
    _emitBusMarkerThrottled();
  }

  void _emitBusMarkerThrottled() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastMarkerEmitMs < _mapUpdateThrottleMs) return;
    _flushBusMarker();
    _updatePulseCircle();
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
  }

  void _updatePulseCircle() {
    if (_disposed || _currentBusPosition == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastCircleUpdateMs < 150) return;
    _lastCircleUpdateMs = now;
    circlesNotifier.value = <Circle>{
      Circle(
        circleId: const CircleId('bus_pulse'),
        center: _currentBusPosition!,
        radius: _pulseRadius.value,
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
    _pulse.dispose();
    markersNotifier.dispose();
    polylinesNotifier.dispose();
    circlesNotifier.dispose();
    cameraTargetNotifier.dispose();
    isOfflineNotifier.dispose();
  }
}
