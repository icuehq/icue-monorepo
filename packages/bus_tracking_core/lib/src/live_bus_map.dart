import 'dart:async';

import 'package:bus_tracking_core/src/live_bus_animator.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

/// Shared live bus map widget with gesture-guarded camera auto-follow,
/// connecting pill, animated GPS-loss banner, and Recenter FAB.
class LiveBusMap extends StatefulWidget {
  const LiveBusMap({
    required this.animator,
    required this.initialTarget,
    required this.loading,
    this.connectingLabel = 'Connecting to live GPS...',
    this.gpsLostLabel = 'GPS signal lost',
    this.recenterLabel = 'Recenter',
    super.key,
  });

  final LiveBusAnimator animator;
  final LatLng initialTarget;
  final bool loading;
  final String connectingLabel;
  final String gpsLostLabel;
  final String recenterLabel;

  @override
  State<LiveBusMap> createState() => _LiveBusMapState();
}

class _LiveBusMapState extends State<LiveBusMap> {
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
    widget.animator.cameraTargetNotifier.addListener(_onCameraTargetChanged);
  }

  @override
  void didUpdateWidget(LiveBusMap old) {
    super.didUpdateWidget(old);
    if (widget.animator != old.animator) {
      old.animator.cameraTargetNotifier.removeListener(_onCameraTargetChanged);
      widget.animator.cameraTargetNotifier.addListener(_onCameraTargetChanged);
    }
  }

  @override
  void dispose() {
    widget.animator.cameraTargetNotifier.removeListener(_onCameraTargetChanged);
    _gestureReset?.cancel();
    _mapReady = false;
    _map?.dispose();
    _map = null;
    super.dispose();
  }

  void _onCameraTargetChanged() {
    final target = widget.animator.cameraTargetNotifier.value;
    if (target != null && _following) unawaited(_recenter(target));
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
    final animator = widget.animator;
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
            valueListenable: animator.markersNotifier,
            builder: (context, markers, _) =>
                ValueListenableBuilder<Set<Polyline>>(
                  valueListenable: animator.polylinesNotifier,
                  builder: (context, polylines, _) =>
                      ValueListenableBuilder<Set<Circle>>(
                        valueListenable: animator.circlesNotifier,
                        builder: (context, circles, _) => GoogleMap(
                          key: const ValueKey('live_tracking_map'),
                          mapToolbarEnabled: false,
                          minMaxZoomPreference: const MinMaxZoomPreference(
                            10,
                            null,
                          ),
                          initialCameraPosition: CameraPosition(
                            target: widget.initialTarget,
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
                            final target = animator.cameraTargetNotifier.value;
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
            child: _ConnectingPill(label: widget.connectingLabel),
          ),
        Positioned(
          top: 48,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<bool>(
            valueListenable: animator.isOfflineNotifier,
            builder: (context, isOffline, _) => _GpsLostBanner(
              isOffline: isOffline,
              label: widget.gpsLostLabel,
            ),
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
                label: Text(widget.recenterLabel),
                onPressed: () {
                  setState(() => _following = true);
                  final bus =
                      animator.currentBusPosition ??
                      animator.cameraTargetNotifier.value;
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
