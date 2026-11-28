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
  test('VehicleLocation parses the first-load payload', () {
    final v = VehicleLocation.fromJson({
      'RouteDetailsId': 7,
      'RouteNo': 'R1',
      'RouteTrackId': 99,
      'coordinates': [
        [12, 77.5],
      ],
      'CoordinatesTime': '10:00:00',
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
    expect(v.driver?.mobile, '9876543210');
    expect(v.stops?.single.pickPoint, 'Gate');
  });

  test('LiveTrack accepts numeric or string route track ids', () {
    final t = LiveTrack.fromJson({
      'RouteTrackId': 5,
      'coordinates': [
        [1, 2],
      ],
    });
    expect(t.routeTrackId, '5');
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
    test('getActiveRoute and getLiveTrack send GET query parameters', () async {
      final api = _FakeApiClient()
        ..body = {'route_id': 12, 'route_track_id': 34};
      final active = await LocationService(api).getActiveRoute(12);
      expect(api.lastPath, '/getactiveroute');
      expect(api.lastQueryParameters, {'route_id': '12'});
      expect(api.lastData, isNull);
      expect(active.routeId, '12');
      expect(active.routeTrackId, '34');

      api.body = {
        'RouteTrackId': 34,
        'coordinates': [
          [12.3, 77.4],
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
      expect(api.lastData, isNull);
      expect(track.routeTrackId, '34');
      expect(track.coordinates.single, [12.3, 77.4]);
    });
  });

  group('ParentTrackingProvider', () {
    ParentStudent student({bool serverless = true}) => ParentStudent(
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

      location.failLiveTrack = true;
      await provider.refresh(polling: true);
      expect(provider.status, TrackingStatus.live);
      expect(provider.liveData, isNotNull);
    });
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
  Future<({int routeId, String? mode})?> getStudentRoute(int studentId) async =>
      (routeId: 12, mode: 'Pickup');

  @override
  Future<RouteCoordinates> getRouteCoordinates({
    required int studentId,
    required int routeDetailsId,
  }) async => const RouteCoordinates(path: <List<double>>[]);
}

class _FakeLocationService extends Fake implements LocationService {
  bool failActiveRoute = false;
  bool failLiveTrack = false;

  @override
  Future<ActiveRoute> getActiveRoute(int routeId) async {
    if (failActiveRoute) throw const NetworkException();
    return const ActiveRoute(routeId: '12', routeTrackId: '34');
  }

  @override
  Future<LiveTrack> getLiveTrack(ActiveRoute route) async {
    if (failLiveTrack) throw const NetworkException();
    return const LiveTrack(
      routeTrackId: '34',
      coordinates: <List<double>>[
        <double>[12.3, 77.4],
      ],
      coordinatesTime: '10:00:00',
      serverTime: '10:00:05',
    );
  }
}
