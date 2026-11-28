import 'package:parent_transport/src/models/vehicle_location.dart';

/// Started route of a student (`/getStuRtDetails`), used to resolve the active
/// run and fallback stop/contact settings.
class ActiveStudentRoute {
  const ActiveStudentRoute({
    required this.routeId,
    this.routeNo,
    this.mode,
    this.pointName,
    this.latLng,
    this.pointOfContact,
    this.isServerLessConfig,
  });

  factory ActiveStudentRoute.fromJson(Map<String, dynamic> json) =>
      ActiveStudentRoute(
        routeId: (json['Id'] as num).toInt(),
        routeNo: json['RtNo'] as String?,
        mode: json['Mode'] as String?,
        pointName: json['PntName'] as String?,
        latLng: (json['LatLng'] as List<dynamic>?)
            ?.map((v) => (v as num).toDouble())
            .toList(),
        pointOfContact: json['PointOfContact'] as String?,
        isServerLessConfig: json['IsServerLessCnfg'] as bool?,
      );

  final int routeId;
  final String? routeNo;
  final String? mode;
  final String? pointName;
  final List<double>? latLng;
  final String? pointOfContact;
  final bool? isServerLessConfig;
}

/// The serverless tracking pair: which run of a route is active.
class ActiveRoute {
  const ActiveRoute({required this.routeId, required this.routeTrackId});

  factory ActiveRoute.fromJson(Map<String, dynamic> json) => ActiveRoute(
    routeId: '${json['route_id']}',
    routeTrackId: '${json['route_track_id']}',
  );

  final String routeId;
  final String routeTrackId;
}

/// Latest position on the serverless tracker (`/getlivetrack`).
/// `coordinates` holds recent [lat, lng] fixes, newest last.
class LiveTrack {
  const LiveTrack({
    required this.routeTrackId,
    required this.coordinates,
    required this.coordinatesTime,
    required this.serverTime,
    this.routeDetailsId = '',
    this.coordinatesSpeed = 0,
  });

  factory LiveTrack.fromJson(Map<String, dynamic> json) => LiveTrack(
    routeTrackId: '${json['RouteTrackId']}',
    routeDetailsId: json['RouteDetailsId']?.toString() ?? '',
    coordinates: (json['coordinates'] as List<dynamic>? ?? <dynamic>[])
        .map(
          (e) =>
              (e as List<dynamic>).map((v) => (v as num).toDouble()).toList(),
        )
        .toList(),
    coordinatesTime: json['CoordinatesTime'] as String? ?? '',
    coordinatesSpeed: (json['CoordinatesSpeed'] as num?)?.toDouble() ?? 0.0,
    serverTime: json['ServerTime'] as String? ?? '',
  );

  final String routeTrackId;
  final String routeDetailsId;
  final List<List<double>> coordinates;
  final String coordinatesTime;
  final double coordinatesSpeed;
  final String serverTime;
}

/// Static trip metadata fetched once per active serverless run (`/tripmetadata`).
class LiveTrackMetadata {
  const LiveTrackMetadata({
    required this.routeNo,
    this.routePreNo,
    this.driver,
    this.stops = const <RouteStop>[],
    this.mode,
  });

  factory LiveTrackMetadata.fromJson(Map<String, dynamic> json) =>
      LiveTrackMetadata(
        routeNo: json['RouteNo'] as String? ?? '',
        routePreNo: json['RoutePRENo']?.toString(),
        driver: json['DriverData'] == null
            ? null
            : DriverData.fromJson(json['DriverData'] as Map<String, dynamic>),
        stops: (json['routeCoOrdinates'] as List<dynamic>? ?? <dynamic>[])
            .map((e) => RouteStop.fromJson(e as Map<String, dynamic>))
            .toList(),
        mode: json['Mode'] as String?,
      );

  final String routeNo;
  final String? routePreNo;
  final DriverData? driver;
  final List<RouteStop> stops;
  final String? mode;
}

/// ETA and route-message availability for serverless tracking (`/getEtaByRtId`).
class RouteEta {
  const RouteEta({
    this.msgAvailable = false,
    this.etaValue,
    this.etaHide = false,
  });

  factory RouteEta.fromJson(Map<String, dynamic> json) => RouteEta(
    msgAvailable: json['MsgAvailable'] as bool? ?? false,
    etaValue: json['ETAValue'] as String?,
    etaHide: json['ETAHIDE'] as bool? ?? false,
  );

  final bool msgAvailable;
  final String? etaValue;
  final bool etaHide;
}
