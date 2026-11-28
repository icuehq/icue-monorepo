import 'dart:async';

import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:parent_l10n/parent_l10n.dart';
import 'package:parent_transport/src/models/live_data.dart';
import 'package:parent_transport/src/ui/widgets/live_bus_animator.dart';

const _assets = 'packages/parent_transport/assets';
const _fallbackCenter = LatLng(17.4065, 78.4772);

/// Google map with border+fill route polyline, stops, pulse circle, and a bus
/// that follows road segments smoothly with dead reckoning and GPS-loss status.
class LiveMap extends StatefulWidget {
  const LiveMap({
    required this.data,
    required this.student,
    required this.loading,
    required this.pollInterval,
    super.key,
  });

  final LiveData? data;
  final ParentStudent student;
  final bool loading;
  final Duration pollInterval;

  @override
  State<LiveMap> createState() => _LiveMapState();
}

class _LiveMapState extends State<LiveMap> with TickerProviderStateMixin {
  late final LiveBusAnimator _animator = LiveBusAnimator(vsync: this);
  GoogleMapController? _map;
  bool _mapReady = false;
  bool _hasDoneInitialCamera = false;
  bool _following = true;
  bool _userGesture = false;
  bool _recentering = false;
  LatLng? _pendingCameraTarget;
  Timer? _gestureReset;

  @override
  void initState() {
    super.initState();
    _animator.cameraTargetNotifier.addListener(_onCameraTargetChanged);
    unawaited(_loadIcons());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pushData();
  }

  @override
  void didUpdateWidget(LiveMap old) {
    super.didUpdateWidget(old);
    if (widget.data != old.data ||
        widget.student.id != old.student.id ||
        widget.pollInterval != old.pollInterval) {
      _pushData();
    }
  }

  @override
  void dispose() {
    _animator.cameraTargetNotifier.removeListener(_onCameraTargetChanged);
    _animator.dispose();
    _gestureReset?.cancel();
    _mapReady = false;
    _map?.dispose();
    _map = null;
    super.dispose();
  }

  void _pushData() {
    final l10n = ParentLocalizations.of(context);
    _animator.onData(
      widget.data,
      student: widget.student,
      schoolLabel: l10n.school,
      yourPointLabel: l10n.yourPoint,
      pollInterval: widget.pollInterval,
    );
  }

  Future<BitmapDescriptor> _icon(String file, {double? height, Size? size}) =>
      BitmapDescriptor.asset(
        size == null
            ? ImageConfiguration.empty
            : ImageConfiguration(size: size),
        '$_assets/$file',
        height: height,
      );

  Future<void> _loadIcons() async {
    final icons = await Future.wait([
      _icon('bus.webp', height: 30),
      _icon('bus-disable.webp', height: 40),
      _icon('school.png', size: const Size(45, 45)),
      _icon('student-map.png', size: const Size(45, 45)),
    ]);
    if (!mounted) return;
    _animator.updateIcons(
      bus: icons[0],
      busOff: icons[1],
      school: icons[2],
      student: icons[3],
    );
  }

  void _onCameraTargetChanged() {
    final target = _animator.cameraTargetNotifier.value;
    if (target != null && _following) unawaited(_recenter(target));
  }

  LatLng _initialCameraTarget() {
    final bus = widget.data?.busPosition;
    if (bus != null) return bus;
    final pick = widget.student.pickCoordinates;
    if (pick != null && pick.length >= 2) return LatLng(pick.first, pick.last);
    final school = widget.student.schoolPoint;
    if (school != null && school.length >= 2) {
      return LatLng(school.first, school.last);
    }
    return _fallbackCenter;
  }

  Future<void> _recenter(LatLng target, {bool forceZoom = false}) async {
    final map = _map;
    if (!mounted || !_mapReady || map == null || !_following) return;
    if (!target.latitude.isFinite || !target.longitude.isFinite) return;
    if (_recentering) {
      _pendingCameraTarget = target;
      return;
    }
    _recentering = true;
    _pendingCameraTarget = null;
    try {
      final update = (forceZoom || !_hasDoneInitialCamera)
          ? CameraUpdate.newLatLngZoom(target, 18)
          : CameraUpdate.newLatLng(target);
      _hasDoneInitialCamera = true;
      await map.animateCamera(update);
    } on PlatformException {
      if (mounted) _mapReady = false;
    } on Object {
      // Controller may be disposed mid-animation when leaving the page.
    } finally {
      if (mounted) {
        _recentering = false;
        final pending = _pendingCameraTarget;
        if (pending != null && _following) {
          _pendingCameraTarget = null;
          unawaited(_recenter(pending));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    return Stack(
      children: [
        Listener(
          behavior: HitTestBehavior.translucent,
          onPointerMove: (event) {
            if (event.delta.distance > 1.0) {
              _gestureReset?.cancel();
              _userGesture = true;
            }
          },
          onPointerUp: (_) {
            _gestureReset?.cancel();
            _gestureReset = Timer(
              const Duration(milliseconds: 250),
              () => _userGesture = false,
            );
          },
          onPointerCancel: (_) {
            _gestureReset?.cancel();
            _userGesture = false;
          },
          child: ValueListenableBuilder<Set<Marker>>(
            valueListenable: _animator.markersNotifier,
            builder: (context, markers, _) =>
                ValueListenableBuilder<Set<Polyline>>(
                  valueListenable: _animator.polylinesNotifier,
                  builder: (context, polylines, _) =>
                      ValueListenableBuilder<Set<Circle>>(
                        valueListenable: _animator.circlesNotifier,
                        builder: (context, circles, _) => GoogleMap(
                          key: const ValueKey('live_tracking_map'),
                          mapToolbarEnabled: false,
                          minMaxZoomPreference: const MinMaxZoomPreference(
                            10,
                            null,
                          ),
                          initialCameraPosition: CameraPosition(
                            target: _initialCameraTarget(),
                            zoom: 18,
                          ),
                          trafficEnabled: true,
                          markers: markers,
                          polylines: polylines,
                          circles: circles,
                          onMapCreated: (controller) {
                            if (!mounted) {
                              controller.dispose();
                              return;
                            }
                            _map = controller;
                            _mapReady = true;
                            _pushData();
                            final target = _animator.cameraTargetNotifier.value;
                            if (target != null && _following) {
                              unawaited(_recenter(target));
                            }
                          },
                          onCameraMoveStarted: () {
                            if (_userGesture && _following && !_recentering) {
                              setState(() => _following = false);
                            }
                          },
                          onCameraIdle: () {
                            _recentering = false;
                            _userGesture = false;
                          },
                        ),
                      ),
                ),
          ),
        ),
        if (widget.loading)
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: _ConnectingPill(label: l10n.connectingToLiveGps),
          ),
        Positioned(
          top: 48,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<bool>(
            valueListenable: _animator.isOfflineNotifier,
            builder: (context, isOffline, _) =>
                _GpsLostBanner(isOffline: isOffline, label: l10n.gpsSignalLost),
          ),
        ),
        if (!_following)
          Positioned(
            left: 0,
            right: 0,
            bottom: 16,
            child: Center(
              child: FloatingActionButton.extended(
                icon: const Icon(Icons.directions_bus_outlined),
                label: Text(l10n.recenter),
                onPressed: () {
                  setState(() => _following = true);
                  final bus =
                      _animator.currentBusPosition ??
                      _animator.cameraTargetNotifier.value;
                  if (bus != null) unawaited(_recenter(bus, forceZoom: true));
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _ConnectingPill extends StatelessWidget {
  const _ConnectingPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    ),
  );
}

class _GpsLostBanner extends StatelessWidget {
  const _GpsLostBanner({required this.isOffline, required this.label});

  final bool isOffline;
  final String label;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 400),
    switchInCurve: Curves.easeOut,
    switchOutCurve: Curves.easeIn,
    transitionBuilder: (child, animation) => SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, -1),
        end: Offset.zero,
      ).animate(animation),
      child: FadeTransition(opacity: animation, child: child),
    ),
    child: isOffline
        ? Align(
            key: const ValueKey('gps_lost'),
            alignment: Alignment.topCenter,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.orange.shade50.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.orange.shade200),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.gps_off_rounded,
                    size: 14,
                    color: Colors.orange.shade700,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.orange.shade800,
                    ),
                  ),
                ],
              ),
            ),
          )
        : const SizedBox.shrink(key: ValueKey('gps_ok')),
  );
}
