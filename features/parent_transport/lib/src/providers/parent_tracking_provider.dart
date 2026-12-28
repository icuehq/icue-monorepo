import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:bus_tracking_core/bus_tracking_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:injectable/injectable.dart';
import 'package:parent_transport/src/models/live_data.dart';
import 'package:parent_transport/src/models/live_track.dart';
import 'package:parent_transport/src/models/route_coordinates.dart';
import 'package:parent_transport/src/models/vehicle_location.dart';
import 'package:parent_transport/src/services/location_service.dart';
import 'package:parent_transport/src/services/parent_transport_service.dart';

enum TrackingStatus {
  /// First fetch in flight.
  loading,

  /// The bus is on the map.
  live,

  /// No run is active yet today.
  notStarted,

  /// The run finished.
  completed,

  /// The server refused or returned nothing usable; see
  /// [ParentTrackingProvider.message].
  unavailable,
}

class _Superseded implements Exception {
  const _Superseded();
}

/// Live bus tracking for the selected student. Students on the serverless
/// tracker (`isServerLessConfig`) use [LocationService]; the others poll the
/// school server. Route data is cached in memory per student.
@lazySingleton
class ParentTrackingProvider extends ChangeNotifier {
  ParentTrackingProvider(
    this._service,
    this._location,
    this._auth,
    this._deviceInfo,
  ) {
    _studentIdSeen = _auth.selectedStudent?.id;
    _auth.addListener(_onAuthChanged);
  }

  final ParentTransportService _service;
  final LocationService _location;
  final ParentAuthProvider _auth;
  final ParentDeviceInfo _deviceInfo;

  TrackingStatus status = TrackingStatus.loading;
  String? message;
  LiveData? liveData;

  /// Shown on the info card.
  String routeNo = '';
  int routeTrackId = 0;
  String? driverMobile;

  RouteCoordinates? _route;
  List<RouteStop> _stops = <RouteStop>[];
  String? _mode;
  ActiveStudentRoute? _studentRoute;
  ActiveRoute? _activeRoute;
  LiveTrackMetadata? _metadata;
  int? _routeDetailsId;
  int? _studentIdSeen;

  /// Bumped by [reset] so a refresh still in flight cannot write old data back.
  int _generation = 0;

  ParentStudent? get student => _auth.selectedStudent;
  bool get isLive => status == TrackingStatus.live;

  void _onAuthChanged() {
    final id = _auth.selectedStudent?.id;
    if (id == _studentIdSeen) return;
    _studentIdSeen = id;
    reset();
  }

  /// Forgets all cached route data (student changed or tracking restarted).
  void reset() {
    _generation++;
    status = TrackingStatus.loading;
    message = null;
    liveData = null;
    routeNo = '';
    routeTrackId = 0;
    driverMobile = null;
    _route = null;
    _stops = <RouteStop>[];
    _mode = null;
    _studentRoute = null;
    _activeRoute = null;
    _metadata = null;
    _routeDetailsId = null;
    notifyListeners();
  }

  /// Adaptive polling interval: 10 s when stopped, 3 s within 500 m of the
  /// student's stop, 5 s otherwise.
  Duration nextPollInterval() {
    final data = liveData;
    if (data == null) return const Duration(seconds: 5);
    final stopCoords = data.studentStop?.coordinates;
    final stop = (stopCoords != null && stopCoords.length >= 2)
        ? LatLng(stopCoords.first, stopCoords.last)
        : null;
    return adaptivePollInterval(
      speedKmh: data.speed,
      bus: data.busPosition,
      studentStop: stop,
    );
  }

  /// One refresh. [polling] is false for the first call of a page visit.
  Future<void> refresh({bool polling = false}) async {
    final current = student;
    if (current == null) return;
    final generation = _generation;
    try {
      if (current.isServerLessConfig ?? false) {
        await _refreshServerless(current, polling: polling);
      } else {
        await _refreshServer(current, polling: polling);
      }
    } on _Superseded {
      // [reset] ran meanwhile; this result belongs to the previous visit.
    } on ApiException catch (error) {
      if (generation != _generation) return;
      // Keep the last fix on screen during live polling; fail out of loading
      // on initial failure so the page stops polling and shows an error dialog.
      if (liveData == null) {
        // A 5xx message is server internals; the page shows its own text.
        _finish(
          TrackingStatus.unavailable,
          message: error is ServerException ? null : error.message,
        );
      }
    } finally {
      notifyListeners();
    }
  }

  Future<void> _refreshServer(
    ParentStudent student, {
    required bool polling,
  }) async {
    final result = await _latest(
      _service.getVehicleLocation(
        studentId: student.id,
        routeCached: _route != null,
        silent: polling,
      ),
    );
    switch (result) {
      case VehicleLocationNone():
        _finish(
          _route != null ? TrackingStatus.completed : TrackingStatus.notStarted,
        );
      case VehicleLocationRefused(:final message):
        _finish(TrackingStatus.unavailable, message: message);
      case VehicleLocationData(:final location):
        final firstLoad = _route == null;
        routeNo = location.routeNo.isEmpty ? routeNo : location.routeNo;
        routeTrackId = location.routeTrackId;
        _mode = location.mode ?? _mode;
        if (location.driver != null) driverMobile = location.driver!.mobile;
        if (location.stops != null) _stops = location.stops!;
        await _latest(_loadRoute(student.id, location.routeDetailsId));
        status = TrackingStatus.live;
        message = null;
        liveData = _buildLiveData(
          student: student,
          fix: location.coordinates.firstOrNull ?? const <double>[],
          coordinatesTime: location.coordinatesTime,
          serverTime: location.serverTime,
          speed: location.coordinatesSpeed,
          etaValue: location.etaValue,
          msgAvailable: location.msgAvailable,
        );
        if (firstLoad && !polling) unawaited(_ping(student));
    }
  }

  Future<void> _refreshServerless(
    ParentStudent student, {
    required bool polling,
  }) async {
    var route = _studentRoute;
    if (route == null) {
      route = await _latest(_service.getStudentRoute(student.id));
      if (route == null) return _finish(TrackingStatus.notStarted);
      _studentRoute = route;
      _mode = route.mode;
    }
    if (route.isServerLessConfig == false) {
      return _refreshServer(student, polling: polling);
    }

    var active = _activeRoute;
    final firstLoad = active == null;
    if (active == null) {
      active = await _latest(_location.getActiveRoute(route.routeId));
      if (active == null) {
        return _finish(
          _route != null ? TrackingStatus.completed : TrackingStatus.notStarted,
        );
      }
      _activeRoute = active;
      _routeDetailsId = route.routeId;
      await _latest(_loadRoute(student.id, route.routeId));
      if (!polling) unawaited(_ping(student));
    }

    final metadataFuture = _metadata == null
        ? _safeMetadata(student.id, active)
        : Future<LiveTrackMetadata?>.value(_metadata);
    final etaFuture = (student.showEta ?? true)
        ? _safeEta(student.id, active.routeTrackId, student.pickPoint)
        : Future<RouteEta?>.value();
    final trackFuture = _location.getLiveTrack(active);

    // Await sequentially so trackFuture's ApiException propagates directly
    // (Record.wait wraps it in ParallelWaitError) while all three run concurrently.
    final trackResult = await _latest(trackFuture);
    final metadata = await _latest(metadataFuture);
    final eta = await _latest(etaFuture);

    switch (trackResult) {
      case LiveTrackEnded():
        _finish(TrackingStatus.completed);
      case LiveTrackNone():
        _finish(
          _route != null ? TrackingStatus.completed : TrackingStatus.notStarted,
        );
      case LiveTrackData(:final track):
        if (metadata != null) _metadata = metadata;
        final metaRouteNo = _metadata?.routeNo ?? '';
        if (metaRouteNo.isNotEmpty) {
          routeNo = metaRouteNo;
        } else if ((route.routeNo ?? '').isNotEmpty) {
          routeNo = route.routeNo!;
        }
        routeTrackId = int.tryParse(track.routeTrackId) ?? 0;
        _mode = route.mode ?? _metadata?.mode ?? _mode;
        if (_metadata != null && _metadata!.stops.isNotEmpty) {
          _stops = _metadata!.stops;
        }
        driverMobile = resolveServerlessContact(
          pointOfContact: route.pointOfContact,
          metadata: _metadata,
        );
        // Ensure route polyline is loaded even if active route arrived late.
        if (firstLoad && _route == null) {
          await _latest(_loadRoute(student.id, route.routeId));
        }
        status = TrackingStatus.live;
        message = null;
        liveData = _buildLiveData(
          student: student,
          // Serverless `/getlivetrack` appends newest coordinates at the tail.
          fix: track.coordinates.lastOrNull ?? const <double>[],
          coordinatesTime: track.coordinatesTime,
          serverTime: track.serverTime,
          speed: track.coordinatesSpeed,
          etaValue: eta?.etaHide == true ? null : eta?.etaValue,
          msgAvailable: eta?.msgAvailable,
        );
    }
  }

  /// Abandons the refresh when [reset] ran while [request] was pending.
  Future<T> _latest<T>(Future<T> request) async {
    final generation = _generation;
    final result = await request;
    if (generation != _generation) throw const _Superseded();
    return result;
  }

  Future<LiveTrackMetadata?> _safeMetadata(
    int studentId,
    ActiveRoute route,
  ) async {
    try {
      return await _location.getTripMetadata(
        studentId: studentId,
        route: route,
      );
    } on ApiException {
      return null;
    }
  }

  Future<RouteEta?> _safeEta(
    int studentId,
    String routeTrackId,
    String? pickPoint,
  ) async {
    try {
      return await _service.getEtaByRouteTrackId(
        studentId: studentId,
        routeTrackId: routeTrackId,
        pickPoint: pickPoint,
      );
    } on ApiException {
      return null;
    }
  }

  /// Resolves the driver/PRE phone number for serverless tracking according to
  /// `PointOfContact` (`null`/empty = hidden, `'PRE_NO'` = PRE number, else driver).
  @visibleForTesting
  static String? resolveServerlessContact({
    required String? pointOfContact,
    required LiveTrackMetadata? metadata,
  }) {
    if (pointOfContact == null || pointOfContact.isEmpty) return null;
    if (pointOfContact == 'PRE_NO') return metadata?.routePreNo;
    return metadata?.driver?.mobile;
  }

  void _finish(TrackingStatus end, {String? message}) {
    status = end;
    this.message = message;
    liveData = null;
    _route = null;
    _stops = <RouteStop>[];
    _studentRoute = null;
    _activeRoute = null;
    _metadata = null;
  }

  /// Fetches the route path, or reuses the cached one while the server says it is current.
  Future<void> _loadRoute(int studentId, int routeDetailsId) async {
    final cached = _route;
    if (cached != null && _routeDetailsId == routeDetailsId) {
      final date = cached.defaultRouteDate;
      final stale = date == null
          ? true
          : await _latest(
              _service.routeChanged(
                studentId: studentId,
                routeDetailsId: routeDetailsId,
                traceDate: date,
              ),
            );
      if (!stale) return;
    }
    _route = await _latest(
      _service.getRouteCoordinates(
        studentId: studentId,
        routeDetailsId: routeDetailsId,
      ),
    );
    _routeDetailsId = routeDetailsId;
  }

  Future<void> _ping(ParentStudent student) async {
    try {
      await _service.pingConnectionStats(
        studentId: student.id,
        contact: student.primaryContact,
        deviceInfo: _deviceInfo.json,
        now: DateTime.now(),
      );
    } on ApiException {
      // Statistics only.
    }
  }

  LiveData _buildLiveData({
    required ParentStudent student,
    required List<double> fix,
    required String coordinatesTime,
    required String serverTime,
    required double speed,
    String? etaValue,
    bool? msgAvailable,
  }) {
    final polyline = (_route?.path ?? <List<double>>[])
        .where((e) => e.length >= 2 && e.first.isFinite && e.last.isFinite)
        .map((e) => LatLng(e.first, e.last))
        .toList();
    return LiveData(
      coordinates: fix,
      polyline: polyline,
      hasNetwork: fixAgeSeconds(coordinatesTime, serverTime) < 25,
      speed: speed,
      studentStop: _studentStop(student),
      stops: _stops,
      etaValue: etaValue,
      msgAvailable: msgAvailable,
    );
  }

  /// The stop where this student boards (`Pickup`) or leaves (`Drop`) the bus,
  /// falling back to the coordinate returned by `/getStuRtDetails`.
  RouteStop? _studentStop(ParentStudent student) {
    final point = switch (_mode) {
      'Pickup' => student.pickPoint,
      'Drop' => student.dropPoint,
      _ => null,
    };
    if (point != null) {
      final matched = _stops.where((s) => s.pickPoint == point).firstOrNull;
      if (matched != null) return matched;
    }
    final fallbackCoords = _studentRoute?.latLng;
    if (fallbackCoords != null && fallbackCoords.length >= 2) {
      return RouteStop(
        pickPoint: _studentRoute?.pointName ?? point,
        coordinates: fallbackCoords,
      );
    }
    return null;
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
