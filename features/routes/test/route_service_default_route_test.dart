import 'package:api_client/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routes/src/services/route_road_alignment_service.dart';
import 'package:routes/src/services/route_service.dart';

class _StubApiClient extends Fake implements ApiClient {
  _StubApiClient(this.body);

  final Object? body;
  Object? lastData;

  @override
  T parse<T>(Response<dynamic> response, T Function(dynamic data) fromJson) =>
      fromJson(response.data);

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? headers,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    lastData = data;
    return Response<T>(
      data: body as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }
}

void main() {
  test('getDefaultRouteCoordinates reads the recorded trip in order', () async {
    final api = _StubApiClient({
      'err': false,
      'Record': {
        'RouteDetailsId': 2369,
        'DefaultRouteCoordinates': [
          {
            'coordinates': [17.4692496, 78.3686422],
            'speed': 0,
          },
          {'coordinates': <Object>[]},
          {
            'coordinates': [17.4696115, 78.3684447],
            'speed': 1.9,
          },
        ],
      },
    });

    final points = await RouteService(api)
        .getDefaultRouteCoordinates(routeDetailsId: 2369);

    expect((api.lastData! as Map)['RouteDetailsId'], 2369);
    expect(points, const [
      RouteLatLng(17.4692496, 78.3686422),
      RouteLatLng(17.4696115, 78.3684447),
    ]);
  });

  test('getDefaultRouteCoordinates is empty when none is recorded', () async {
    final points = await RouteService(_StubApiClient({'err': true}))
        .getDefaultRouteCoordinates(routeDetailsId: 1);

    expect(points, isEmpty);
  });
}
