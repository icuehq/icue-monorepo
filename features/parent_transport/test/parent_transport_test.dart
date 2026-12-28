import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parent_transport/src/models/live_track.dart';
import 'package:parent_transport/src/models/route_coordinates.dart';
import 'package:parent_transport/src/models/transport_record.dart';
import 'package:parent_transport/src/models/vehicle_location.dart';
import 'package:parent_transport/src/providers/parent_tracking_provider.dart';
import 'package:parent_transport/src/services/location_service.dart';
import 'package:parent_transport/src/services/parent_transport_service.dart';

class _FakeApiClient extends Fake implements ApiClient {
  @override
  T parse<T>(Response<dynamic> response, T Function(dynamic data) fromJson) =>
      fromJson(response.data);

  int status = 200;
  dynamic body;
  String? lastPath;
  Map<String, dynamic>? lastData;
  Map<String, dynamic>? lastQueryParameters;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? headers,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    lastPath = path;
    lastQueryParameters = queryParameters;
    return Response<T>(
      data: body as T,
      statusCode: status,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? headers,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    lastPath = path;
    lastData = data as Map<String, dynamic>?;
    return Response<T>(
      data: body as T,
      statusCode: status,
      requestOptions: RequestOptions(path: path),
    );
  }
}

void main() {
  test('VehicleLocation parses the first-load payload and speed', () {
    final v = VehicleLocation.fromJson({
      'RouteDetailsId': 7,
      'RouteNo': 'R1',
      'RouteTrackId': 99,
      'coordinates': [
        [12, 77.5],
      ],
      'CoordinatesTime': '10:00:00',
      'CoordinatesSpeed': 32.5,
      'ServerTime': '10:00:05',
      'MsgAvailable': true,
      'Mode': 'Pickup',
      'DriverData': {'Name': 'A', 'Mobile': 9876543210, 'VehicleNumber': 'X'},
      'routeCoOrdinates': [
        {
          'PickPoint': 'Gate',
          'coordinates': [12.1, 77.6],
        },
      ],
    });
    expect(v.coordinates.first, [12.0, 77.5]);
    expect(v.coordinatesSpeed, 32.5);
    expect(v.driver?.mobile, '9876543210');
    expect(v.stops?.single.pickPoint, 'Gate');
  });

  test('LiveTrack accepts numeric or string route track ids and speed', () {
    final t = LiveTrack.fromJson({
      'RouteTrackId': 5,
      'RouteDetailsId': 12,
      'CoordinatesSpeed': 18,
      'coordinates': [
        [1, 2],
      ],
    });
    expect(t.routeTrackId, '5');
    expect(t.routeDetailsId, '12');
    expect(t.coordinatesSpeed, 18.0);
  });

  group('ParentTransportService', () {
    test('getVehicleLocation maps 204 to none', () async {
      final api = _FakeApiClient()..status = 204;
      final result = await ParentTransportService(api)
          .getVehicleLocation(studentId: 1, routeCached: true);
      expect(result, isA<VehicleLocationNone>());
      expect(api.lastData, {
        'StudentId': 1,
        'isCoOrdinatesAvailable': true,
        'updateApp': true,
      });
    });

    test('getVehicleLocation passes a refusal message through', () async {
      final api = _FakeApiClient()
        ..status = 202
        ..body = {'err': true, 'message': 'Not allowed'};
      final result = await ParentTransportService(api)
          .getVehicleLocation(studentId: 1, routeCached: false);
      expect((result as VehicleLocationRefused).message, 'Not allowed');
    });

    test('getStudentRoute picks only started route', () async {
      final api = _FakeApiClient()
        ..body = {
          'Routes': [
            {'Id': 10, 'Mode': 'Pickup', 'RtStarted': false},
            {
              'Id': 12,
              'RtNo': 'R12',
              'Mode': 'Drop',
              'RtStarted': true,
              'PointOfContact': 'PRE_NO',
              'LatLng': [17.4, 78.4],
              'IsServerLessCnfg': true,
            },
          ],
        };
      final route = await ParentTransportService(api).getStudentRoute(1);
      expect(route?.routeId, 12);
      expect(route?.mode, 'Drop');
      expect(route?.pointOfContact, 'PRE_NO');
      expect(route?.latLng, [17.4, 78.4]);
      expect(route?.isServerLessConfig, isTrue);
    });

    test('getTransportRecords sends US dates', () async {
      final api = _FakeApiClient()
        ..body = {
          'data': [
            {
              'Id': 1,
              'RouteNo': 'R1',
              'Mode': 'Pickup',
              'Date': '07/03/2026',
              'Time': '08:00',
              'Msg': 'Boarded',
            },
          ],
        };
      final list = await ParentTransportService(api).getTransportRecords(
        studentId: 2,
        from: DateTime(2026, 3),
        to: DateTime(2026, 3, 7),
      );
      expect(list.single.isPickup, isTrue);
      expect(api.lastData?['FromDate'], '03/01/2026');
      expect(api.lastData?['ToDate'], '03/07/2026');
    });

    test('TransportRecord.isPickup is false for drops', () {
      expect(
        TransportRecord.fromJson({'Id': 1, 'Mode': 'Drop'}).isPickup,
        isFalse,
      );
    });
  });

  group('LocationService', () {
    test('getActiveRoute, getTripMetadata, and getLiveTrack send GET params and map statuses', () async {
      final api = _FakeApiClient()
        ..body = {'route_id': 12, 'route_track_id': 34};
      final active = await LocationService(api).getActiveRoute(12);
      expect(api.lastPath, '/getactiveroute');
      expect(api.lastQueryParameters, {'route_id': '12'});
      expect(api.lastData, isNull);
      expect(active?.routeId, '12');
      expect(active?.routeTrackId, '34');

      api.body = {
        'RouteNo': 'R12',
        'RoutePRENo': '9888877777',
        'DriverData': {
          'Name': 'D',
          'Mobile': '9111122222',
          'VehicleNumber': 'V',
        },
        'routeCoOrdinates': [
          {
            'PickPoint': 'Main Gate',
            'coordinates': [12.31, 77.41],
          },
        ],
      };
      final meta = await LocationService(api)
          .getTripMetadata(studentId: 42, route: active!);
      expect(api.lastPath, '/tripmetadata');
      expect(api.lastQueryParameters, {
        'student_id': '42',
        'route_id': '12',
        'route_track_id': '34',
      });
      expect(meta?.routeNo, 'R12');
      expect(meta?.routePreNo, '9888877777');

      api.body = {
        'RouteTrackId': 34,
        'CoordinatesSpeed': 24.5,
        'coordinates': [
          [12.3, 77.4],
          [12.305, 77.405],
        ],
        'CoordinatesTime': '10:00:00',
        'ServerTime': '10:00:05',
      };
      final track = await LocationService(api).getLiveTrack(active);
      expect(api.lastPath, '/getlivetrack');
      expect(api.lastQueryParameters, {
        'route_id': '12',
        'route_track_id': '34',
      });
      expect(track, isA<LiveTrackData>());
      final data = (track as LiveTrackData).track;
      expect(data.routeTrackId, '34');
      expect(data.coordinatesSpeed, 24.5);
      expect(data.coordinates.last, [12.305, 77.405]);

      api
        ..status = 201
        ..body = null;
      expect(
        await LocationService(api).getLiveTrack(active),
        isA<LiveTrackEnded>(),
      );

      api.status = 204;
      expect(
        await LocationService(api).getLiveTrack(active),
        isA<LiveTrackNone>(),
      );
      expect(await LocationService(api).getActiveRoute(12), isNull);
    });
  });

  group('ParentTrackingProvider', () {
    ParentStudent student({
      bool serverless = true,
      String? pickPoint = 'Gate',
      bool? showEta = true,
    }) => ParentStudent(
      organizationId: 1,
      branchId: 1,
      zoneId: 1,
      id: 42,
      name: 'Stu',
      admissionNumber: 'A1',
      classId: 1,
      gender: 'M',
      roles: const <ParentAppFeature>[],
      parentAppFeature: const ParentAppFeature(id: 1, name: ''),
      isServerLessConfig: serverless,
      pickPoint: pickPoint,
      showEta: showEta,
    );

    test('sets unavailable when initial serverless lookup fails', () async {
      final auth = _FakeAuthProvider(student());
      final service = _FakeTransportService();
      final location = _FakeLocationService()..failActiveRoute = true;
      final provider = ParentTrackingProvider(
        service,
        location,
        auth,
        _FakeDeviceInfo(),
      );

      await provider.refresh();

      expect(provider.status, TrackingStatus.unavailable);
      expect(provider.message, const NetworkException().message);
      expect(provider.liveData, isNull);
    });

    test(
      'hides the server message when the first live track is a 500',
      () async {
        final provider = ParentTrackingProvider(
          _FakeTransportService(),
          _FakeLocationService()..liveTrackServerError = true,
          _FakeAuthProvider(student()),
          _FakeDeviceInfo(),
        );

        await provider.refresh();

        expect(provider.status, TrackingStatus.unavailable);
        expect(provider.message, isNull);
      },
    );

    test('keeps live data when polling fails after a fix', () async {
      final auth = _FakeAuthProvider(student());
      final service = _FakeTransportService();
      final location = _FakeLocationService();
      final provider = ParentTrackingProvider(
        service,
        location,
        auth,
        _FakeDeviceInfo(),
      );

      await provider.refresh();
      expect(provider.status, TrackingStatus.live);
      expect(provider.liveData, isNotNull);
      expect(provider.liveData?.coordinates, [12.305, 77.405]);
      expect(provider.routeNo, 'R12');
      expect(provider.liveData?.etaValue, '4 mins');
      expect(provider.liveData?.msgAvailable, isTrue);
      expect(provider.driverMobile, '9111122222');

      location.failLiveTrack = true;
      await provider.refresh(polling: true);
      expect(provider.status, TrackingStatus.live);
      expect(provider.liveData, isNotNull);
    });

    test('ends tracking with completed on serverless 201', () async {
      final auth = _FakeAuthProvider(student());
      final service = _FakeTransportService();
      final location = _FakeLocationService();
      final provider = ParentTrackingProvider(
        service,
        location,
        auth,
        _FakeDeviceInfo(),
      );

      await provider.refresh();
      expect(provider.isLive, isTrue);

      location.endLiveTrack = true;
      await provider.refresh(polling: true);
      expect(provider.status, TrackingStatus.completed);
      expect(provider.liveData, isNull);
    });

    test('drops a refresh that was still in flight at reset', () async {
      final provider = ParentTrackingProvider(
        _FakeTransportService(),
        _FakeLocationService(),
        _FakeAuthProvider(student()),
        _FakeDeviceInfo(),
      );

      final stale = provider.refresh();
      provider.reset();
      await stale;

      expect(provider.status, TrackingStatus.loading);
      expect(provider.liveData, isNull);
      expect(provider.routeNo, isEmpty);

      await provider.refresh();
      expect(provider.routeNo, 'R12');
    });

    test('resolves serverless contact according to PointOfContact', () {
      const meta = LiveTrackMetadata(
        routeNo: 'R1',
        routePreNo: '9888877777',
        driver: DriverData(name: 'D', mobile: '9111122222', vehicleNumber: 'V'),
      );
      expect(
        ParentTrackingProvider.resolveServerlessContact(
          pointOfContact: null,
          metadata: meta,
        ),
        isNull,
      );
      expect(
        ParentTrackingProvider.resolveServerlessContact(
          pointOfContact: '',
          metadata: meta,
        ),
        isNull,
      );
      expect(
        ParentTrackingProvider.resolveServerlessContact(
          pointOfContact: 'PRE_NO',
          metadata: meta,
        ),
        '9888877777',
      );
      expect(
        ParentTrackingProvider.resolveServerlessContact(
          pointOfContact: 'DRIVER',
          metadata: meta,
        ),
        '9111122222',
      );
    });

    test(
      'computes adaptive poll intervals for stopped, near stop, and normal',
      () async {
        final auth = _FakeAuthProvider(student());
        final service = _FakeTransportService();
        final location = _FakeLocationService()..speed = 0;
        final provider = ParentTrackingProvider(
          service,
          location,
          auth,
          _FakeDeviceInfo(),
        );

        await provider.refresh();
        expect(provider.nextPollInterval(), const Duration(seconds: 10));

        // Move within 500 m of the student stop [12.306, 77.406] at speed 25 km/h.
        location.speed = 25;
        await provider.refresh(polling: true);
        expect(provider.nextPollInterval(), const Duration(seconds: 3));

        // Move > 500 m away from stop at speed 25 km/h.
        location.coords = const [
          [12.5, 77.5],
        ];
        await provider.refresh(polling: true);
        expect(provider.nextPollInterval(), const Duration(seconds: 5));
      },
    );
  });
}

class _FakeAuthProvider extends ChangeNotifier implements ParentAuthProvider {
  _FakeAuthProvider(this.selectedStudent);

  @override
  ParentStudent? selectedStudent;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDeviceInfo extends Fake implements ParentDeviceInfo {
  @override
  Map<String, dynamic> get json => const <String, dynamic>{};
}

class _FakeTransportService extends Fake implements ParentTransportService {
  @override
  Future<ActiveStudentRoute?> getStudentRoute(int studentId) async =>
      const ActiveStudentRoute(
        routeId: 12,
        mode: 'Pickup',
        pointName: 'Gate',
        pointOfContact: 'DRIVER',
        latLng: <double>[12.306, 77.406],
      );

  @override
  Future<RouteEta?> getEtaByRouteTrackId({
    required int studentId,
    required String routeTrackId,
    String? pickPoint,
  }) async => const RouteEta(etaValue: '4 mins', msgAvailable: true);

  @override
  Future<RouteCoordinates> getRouteCoordinates({
    required int studentId,
    required int routeDetailsId,
  }) async => const RouteCoordinates(path: <List<double>>[]);

  @override
  Future<void> pingConnectionStats({
    required int studentId,
    required String? contact,
    required Map<String, dynamic> deviceInfo,
    required DateTime now,
  }) async {}
}

class _FakeLocationService extends Fake implements LocationService {
  bool failActiveRoute = false;
  bool failLiveTrack = false;
  bool liveTrackServerError = false;
  bool endLiveTrack = false;
  double speed = 20;
  List<List<double>> coords = const <List<double>>[
    <double>[12.3, 77.4],
    <double>[12.305, 77.405],
  ];

  @override
  Future<ActiveRoute?> getActiveRoute(int routeId) async {
    if (failActiveRoute) throw const NetworkException();
    return const ActiveRoute(routeId: '12', routeTrackId: '34');
  }

  @override
  Future<LiveTrackMetadata?> getTripMetadata({
    required int studentId,
    required ActiveRoute route,
  }) async => const LiveTrackMetadata(
    routeNo: 'R12',
    routePreNo: '9888877777',
    driver: DriverData(name: 'D', mobile: '9111122222', vehicleNumber: 'V'),
    stops: <RouteStop>[
      RouteStop(pickPoint: 'Gate', coordinates: <double>[12.306, 77.406]),
    ],
  );

  @override
  Future<LiveTrackResult> getLiveTrack(ActiveRoute route) async {
    if (failLiveTrack) throw const NetworkException();
    if (liveTrackServerError) {
      throw const ServerException(message: 'Redis value is not a list');
    }
    if (endLiveTrack) return const LiveTrackEnded();
    return LiveTrackData(
      LiveTrack(
        routeTrackId: '34',
        coordinates: coords,
        coordinatesTime: '10:00:00',
        coordinatesSpeed: speed,
        serverTime: '10:00:05',
      ),
    );
  }
}
