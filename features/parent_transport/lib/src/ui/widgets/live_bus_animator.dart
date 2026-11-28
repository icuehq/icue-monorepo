import 'dart:math';

import 'package:auth/auth.dart';
import 'package:bus_tracking_core/bus_tracking_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:parent_transport/src/models/live_data.dart';
import 'package:parent_transport/src/models/vehicle_location.dart';

/// Pure segment-projection and polyline-snapping helpers used by [LiveBusAnimator]
/// and tested directly without platform maps.
abstract final class RouteSnapping {
  static const double offRouteThresholdMeters = 80;

  /// Distance in metres from [point] to the polyline segment `[a, b]`, plus
  /// the projected point on that segment.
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

  /// Snaps [position] to the closest segment of [polyline] near [anchorIndex]
  /// (with a full fallback if > [offRouteThresholdMeters]), returning the
  /// snapped point, segment index, and whether the fix is off-route.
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
      // Index penalty keeps the bus on its current branch across route loops.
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

/// Drives smooth polyline-following bus animation, 60 m look-ahead bearing,
/// dead reckoning, 2-poll offline debounce, pulse circle, and 30 fps map
/// emission throttling for [LiveMap].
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
  BitmapDescriptor? _schoolIcon;
  BitmapDescriptor? _studentIcon;

  LiveData? _latestData;
  ParentStudent? _latestStudent;
  String _schoolLabel = '';
  String _yourPointLabel = '';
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
    required BitmapDescriptor school,
    required BitmapDescriptor student,
  }) {
    _busIcon = bus;
    _busOffIcon = busOff;
    _schoolIcon = school;
    _studentIcon = student;
    if (_latestData != null && _latestStudent != null) {
      onData(
        _latestData,
        student: _latestStudent!,
        schoolLabel: _schoolLabel,
        yourPointLabel: _yourPointLabel,
        pollInterval: _pollInterval,
      );
    }
  }

  void stopAnimations() {
    _glide.stop();
    _deadReckoningTicker?.stop();
  }

  void onData(
    LiveData? data, {
    required ParentStudent student,
    required String schoolLabel,
    required String yourPointLabel,
    required Duration pollInterval,
  }) {
    if (_disposed) return;
    _latestData = data;
    _latestStudent = student;
    _schoolLabel = schoolLabel;
    _yourPointLabel = yourPointLabel;
    _pollInterval = pollInterval;

    if (data == null) {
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
      polylinesNotifier.value = const <Polyline>{};
      markersNotifier.value = const <Marker>{};
      circlesNotifier.value = const <Circle>{};
      cameraTargetNotifier.value = null;
      return;
    }

    _deadReckoningTicker?.stop();

    if (data.hasNetwork) {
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

    _updatePolyline(data.polyline);
    _updateStaticMarkers(data, student);
    if (_busIcon != null && _busOffIcon != null) {
      _updateAndAnimateBus(data);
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

  void _updateStaticMarkers(LiveData data, ParentStudent student) {
    final statics = <Marker>{};
    final school = student.schoolPoint;
    if (school != null && school.length >= 2 && _schoolIcon != null) {
      statics.add(
        Marker(
          markerId: const MarkerId('school'),
          position: LatLng(school.first, school.last),
          icon: _schoolIcon!,
          infoWindow: InfoWindow(
            title: student.schoolName,
            snippet: _schoolLabel,
          ),
          zIndexInt: 2,
        ),
      );
    }
    final stop = data.studentStop;
    if (stop != null && stop.coordinates.length >= 2 && _studentIcon != null) {
      statics.add(
        Marker(
          markerId: const MarkerId('student'),
          position: LatLng(stop.coordinates.first, stop.coordinates.last),
          icon: _studentIcon!,
          infoWindow: InfoWindow(
            title: stop.pickPoint,
            snippet: _yourPointLabel,
          ),
          zIndexInt: 2,
        ),
      );
    }
    for (final s in data.stops) {
      if (s.coordinates.length < 2) continue;
      if (_isSameStop(s, stop)) continue;
      statics.add(
        Marker(
          markerId: MarkerId(
            'stop_${s.pickPoint ?? s.landMark ?? s.coordinates.join(',')}',
          ),
          position: LatLng(s.coordinates.first, s.coordinates.last),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueAzure,
          ),
          infoWindow: InfoWindow(title: s.pickPoint ?? '', snippet: s.landMark),
          zIndexInt: 1,
        ),
      );
    }
    if (!setEquals(_staticMarkersCache, statics)) {
      _staticMarkersDirty = true;
    }
    _staticMarkersCache = statics;
  }

  bool _isSameStop(RouteStop a, RouteStop? b) {
    if (b == null || b.coordinates.length < 2) return false;
    return a.coordinates.first == b.coordinates.first &&
        a.coordinates.last == b.coordinates.last;
  }

  void _updateAndAnimateBus(LiveData data) {
    final rawPos = data.busPosition;
    if (rawPos == null) return;

    final savedIndex = _lastNearestIndex;
    final snap = RouteSnapping.snapToRoute(
      rawPos,
      data.polyline,
      _lastNearestIndex,
    );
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
    _lastSpeedMps = data.speed / 3.6;

    if (data.polyline.length < 2 || snap.offRoute) {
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

    // Find the current animated position's polyline segment so we only insert
    // intermediate road vertices between current and target.
    final curSnap = RouteSnapping.snapToRoute(
      _currentBusPosition!,
      data.polyline,
      savedIndex,
    );
    final segments = <LatLng>[_currentBusPosition!];
    if (!curSnap.offRoute && curSnap.segmentIndex <= snap.segmentIndex) {
      for (var i = curSnap.segmentIndex + 1; i <= snap.segmentIndex; i++) {
        if (distanceMeters(segments.last, data.polyline[i]) > 2.0) {
          segments.add(data.polyline[i]);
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
