import 'package:api_client/api_client.dart';
import 'package:injectable/injectable.dart';
import 'package:parent_transport/src/models/live_track.dart';

/// Serverless tracking (`/getactiveroute`, `/getlivetrack`) for students on it.
@lazySingleton
class LocationService {
  const LocationService(@Named('location') this._client);

  final ApiClient _client;

  Future<ActiveRoute> getActiveRoute(int routeId) async {
    final response = await _client.get<dynamic>(
      '/getactiveroute',
      queryParameters: <String, dynamic>{'route_id': '$routeId'},
    );
    return _client.parse(
      response,
      (payload) => ActiveRoute.fromJson(payload as Map<String, dynamic>),
    );
  }

  Future<LiveTrack> getLiveTrack(ActiveRoute route) async {
    final response = await _client.get<dynamic>(
      '/getlivetrack',
      queryParameters: <String, dynamic>{
        'route_id': route.routeId,
        'route_track_id': route.routeTrackId,
      },
    );
    return _client.parse(
      response,
      (payload) => LiveTrack.fromJson(payload as Map<String, dynamic>),
    );
  }
}
