import 'dart:async';

import 'package:bus_tracking_core/bus_tracking_core.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:icue_sdk/src/models/live_data.dart';
import 'package:icue_sdk/src/models/user.dart';
import 'package:icue_sdk/src/providers/vehicle_provider.dart';
import 'package:material_ui/material_ui.dart';

/// Orchestrates SDK polling and delegates polyline snapping, path animation,
/// dead reckoning, offline debounce, and throttling to [LiveBusAnimator].
class LiveTrackingController extends WidgetsBindingObserver {
  LiveTrackingController({
    this.provider,
    required this.vsync,
    required this.student,
  }) : animator = LiveBusAnimator(vsync: vsync);

  final VehicleProvider? provider;
  final TickerProvider vsync;
  final User student;
  final LiveBusAnimator animator;

  ValueNotifier<Set<Marker>> get markersNotifier => animator.markersNotifier;
  ValueNotifier<Set<Polyline>> get polylinesNotifier =>
      animator.polylinesNotifier;
  ValueNotifier<Set<Circle>> get circlesNotifier => animator.circlesNotifier;
  ValueNotifier<LatLng?> get cameraTargetNotifier =>
      animator.cameraTargetNotifier;
  ValueNotifier<bool> get isOfflineNotifier => animator.isOfflineNotifier;
  final ValueNotifier<bool> isLoadingNotifier = ValueNotifier(true);

  bool _isDisposed = false;
  bool _isTrackingEnabled = false;
  bool _isPollingActive = false;

  BitmapDescriptor? _schoolIcon;
  BitmapDescriptor? _studentIcon;
  BitmapDescriptor? _stopIcon;
  LiveData? _latestData;

  LatLng? get currentBusPosition => animator.currentBusPosition;

  void init() {
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (!_isDisposed) {
        startTracking(clearAllData: true);
      }
    });
  }

  void updateIcons({
    BitmapDescriptor? bus,
    BitmapDescriptor? busOff,
    BitmapDescriptor? school,
    BitmapDescriptor? student,
    BitmapDescriptor? stop,
  }) {
    _schoolIcon = school;
    _studentIcon = student;
    _stopIcon = stop;

    final latest = _latestData;
    if (latest != null) _pushToAnimator(latest);

    if (bus != null && busOff != null) {
      animator.updateIcons(bus: bus, busOff: busOff);
    }
  }

  void dispose() {
    _isDisposed = true;
    _isTrackingEnabled = false;
    WidgetsBinding.instance.removeObserver(this);
    animator.dispose();
    isLoadingNotifier.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      startTracking();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      stopTracking();
    }
  }

  Future<void> startTracking({bool clearAllData = false}) async {
    if (_isTrackingEnabled) return;
    _isTrackingEnabled = true;
    if (clearAllData) {
      animator.clear();
      await provider?.clearAllData(clearMsg: true, clearHive: false);
    }

    isLoadingNotifier.value = true;

    if (provider != null) {
      if (provider!.liveData != null) {
        _processNewTickData(provider!.liveData!);
      }

      if (!_isTrackingEnabled || _isDisposed) return;

      await provider!.getVehicleLocation(student: student);
    }

    if (!_isTrackingEnabled || _isDisposed) return;
    unawaited(_startPollingLoop());
  }

  void stopTracking() {
    _isTrackingEnabled = false;
    animator.stopAnimations();
  }

  Future<void> _startPollingLoop() async {
    if (_isPollingActive) return;
    _isPollingActive = true;

    while (_isTrackingEnabled && !_isDisposed) {
      try {
        final stopwatch = Stopwatch()..start();

        final newData = await provider?.getVehicleLocation(
          isPolling: true,
          student: student,
        );

        final routeEnded = provider?.routeEnded == true;
        if (routeEnded) {
          stopTracking();
          isLoadingNotifier.value = false;
          break;
        }

        if (!_isDisposed && _isTrackingEnabled) {
          isLoadingNotifier.value = false;
          if (newData != null) _processNewTickData(newData);
        }

        final pollInterval = _computePollInterval();
        final timeToWait = pollInterval - stopwatch.elapsed;
        if (timeToWait > Duration.zero && !_isDisposed && _isTrackingEnabled) {
          await Future<void>.delayed(timeToWait);
        }
      } catch (e, s) {
        debugPrint('Polling error: $e $s');
        await Future<void>.delayed(const Duration(seconds: 5));
      }
    }

    _isPollingActive = false;
  }

  Duration _computePollInterval() {
    final data = _latestData;
    if (data == null) return const Duration(seconds: 5);
    final stopCoords = data.studentPoint?.coordinates;
    final studentStop = (stopCoords != null && stopCoords.length >= 2)
        ? LatLng(stopCoords.first, stopCoords.last)
        : null;
    return adaptivePollInterval(
      speedKmh: data.speed,
      bus: animator.currentBusPosition,
      studentStop: studentStop,
    );
  }

  void _processNewTickData(LiveData live) {
    _latestData = live;
    _pushToAnimator(live);
  }

  void _pushToAnimator(LiveData live) {
    final busPos = live.coordinates.length >= 2
        ? LatLng(live.coordinates.first, live.coordinates.last)
        : null;
    animator.update(
      busPosition: busPos,
      polyline: live.polylineCoordinates,
      hasNetwork: live.hasNetwork,
      speedKmh: live.speed.toDouble(),
      staticMarkers: _buildStaticMarkers(live),
      pollInterval: _computePollInterval(),
    );
  }

  Set<Marker> _buildStaticMarkers(LiveData live) {
    final statics = <Marker>{};
    final school = student.schoolPoint;
    if (school != null && school.length >= 2 && _schoolIcon != null) {
      statics.add(
        Marker(
          markerId: const MarkerId('school'),
          position: LatLng(school.first, school.last),
          icon: _schoolIcon!,
          infoWindow: InfoWindow(
            title: student.schoolName ?? 'School',
            snippet: 'School',
          ),
          zIndexInt: 2,
        ),
      );
    }

    if (live.studentPoint?.coordinates.isNotEmpty == true &&
        _studentIcon != null) {
      statics.add(
        Marker(
          markerId: const MarkerId('student'),
          position: LatLng(
            live.studentPoint!.coordinates.first,
            live.studentPoint!.coordinates.last,
          ),
          icon: _studentIcon!,
          infoWindow: InfoWindow(
            title: live.studentPoint!.pickPoint ?? 'Pickup',
            snippet: 'Your Point',
          ),
          zIndexInt: 2,
        ),
      );
    }

    if (live.busStops != null) {
      for (final stop in live.busStops!) {
        if (stop.coordinates.isEmpty) continue;
        if (live.studentPoint != null &&
            live.studentPoint!.coordinates.isNotEmpty &&
            stop.coordinates.first == live.studentPoint!.coordinates.first &&
            stop.coordinates.last == live.studentPoint!.coordinates.last) {
          continue;
        }
        statics.add(
          Marker(
            markerId: MarkerId(
              'stop_${stop.pickPoint ?? stop.landMark ?? stop.coordinates.join(',')}',
            ),
            position: LatLng(stop.coordinates.first, stop.coordinates.last),
            icon: _stopIcon ??
                BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueAzure,
                ),
            infoWindow: InfoWindow(
              title: stop.pickPoint ?? 'Stop',
              snippet: stop.landMark,
            ),
            zIndexInt: 1,
          ),
        );
      }
    }
    return statics;
  }
}
