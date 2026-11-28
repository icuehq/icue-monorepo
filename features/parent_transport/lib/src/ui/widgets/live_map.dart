import 'dart:async';

import 'package:auth/auth.dart';
import 'package:bus_tracking_core/bus_tracking_core.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:parent_l10n/parent_l10n.dart';
import 'package:parent_transport/src/models/live_data.dart';

const _assets = 'packages/parent_transport/assets';
const _fallbackCenter = LatLng(17.4065, 78.4772);

/// Parent-app adapter around [LiveBusAnimator] and [LiveBusMap]: loads
/// feature assets, builds localized school/stop markers, and forwards fixes.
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
  BitmapDescriptor? _schoolIcon;
  BitmapDescriptor? _studentIcon;

  @override
  void initState() {
    super.initState();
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
    _animator.dispose();
    super.dispose();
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
    _schoolIcon = icons[2];
    _studentIcon = icons[3];
    _pushData();
    _animator.updateIcons(bus: icons[0], busOff: icons[1]);
  }

  void _pushData() {
    final data = widget.data;
    if (data == null) {
      _animator.clear();
      return;
    }
    _animator.update(
      busPosition: data.busPosition,
      polyline: data.polyline,
      hasNetwork: data.hasNetwork,
      speedKmh: data.speed,
      staticMarkers: _buildStaticMarkers(data),
      pollInterval: widget.pollInterval,
    );
  }

  Set<Marker> _buildStaticMarkers(LiveData data) {
    final l10n = ParentLocalizations.of(context);
    final markers = <Marker>{};
    final school = widget.student.schoolPoint;
    if (school != null && school.length >= 2 && _schoolIcon != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('school'),
          position: LatLng(school.first, school.last),
          icon: _schoolIcon!,
          infoWindow: InfoWindow(
            title: widget.student.schoolName,
            snippet: l10n.school,
          ),
          zIndexInt: 2,
        ),
      );
    }
    final stop = data.studentStop;
    if (stop != null && stop.coordinates.length >= 2 && _studentIcon != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('student'),
          position: LatLng(stop.coordinates.first, stop.coordinates.last),
          icon: _studentIcon!,
          infoWindow: InfoWindow(
            title: stop.pickPoint,
            snippet: l10n.yourPoint,
          ),
          zIndexInt: 2,
        ),
      );
    }
    for (final s in data.stops) {
      if (s.coordinates.length < 2) continue;
      if (stop != null &&
          stop.coordinates.length >= 2 &&
          s.coordinates.first == stop.coordinates.first &&
          s.coordinates.last == stop.coordinates.last) {
        continue;
      }
      markers.add(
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
    return markers;
  }

  LatLng _initialTarget() {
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

  @override
  Widget build(BuildContext context) {
    final l10n = ParentLocalizations.of(context);
    return LiveBusMap(
      animator: _animator,
      initialTarget: _initialTarget(),
      loading: widget.loading,
      connectingLabel: l10n.connectingToLiveGps,
      gpsLostLabel: l10n.gpsSignalLost,
      recenterLabel: l10n.recenter,
    );
  }
}
