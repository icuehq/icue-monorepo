import 'package:api_client/api_client.dart';
import 'package:injectable/injectable.dart';
import 'package:parent_transport/src/models/live_track.dart';

/// Outcome of serverless `/getlivetrack`: 201 means ended, 204 means no active data.
sealed class LiveTrackResult {
  const LiveTrackResult();
}

class LiveTrackData extends LiveTrackResult {
  const LiveTrackData(this.track);
  final LiveTrack track;
}

class LiveTrackNone extends LiveTrackResult {
  const LiveTrackNone();
}

class LiveTrackEnded extends LiveTrackResult {
  const LiveTrackEnded();
}

/// Serverless tracking (`/getactiveroute`, `/tripmetadata`, `/getlivetrack`)
/// for students on the Azure tracker.
@lazySingleton
class LocationService {
  const LocationService(@Named('location') this._client);

  final ApiClient _client;

  Future<ActiveRoute?> getActiveRoute(int routeId) async {
    final response = await _client.get<dynamic>(
      '/getactiveroute',
      queryParameters: <String, dynamic>{'route_id': '$routeId'},
    );
    if (response.statusCode == 204) return null;
    return _client.parse(
      response,
      (payload) => payload == null
          ? null
          : ActiveRoute.fromJson(payload as Map<String, dynamic>),
    );
  }

  Future<LiveTrackMetadata?> getTripMetadata({
    required int studentId,
    required ActiveRoute route,
  }) async {
    final response = await _client.get<dynamic>(
      '/tripmetadata',
      queryParameters: <String, dynamic>{
        'student_id': '$studentId',
        'route_id': route.routeId,
        'route_track_id': route.routeTrackId,
      },
    );
    if (response.statusCode == 204) return null;
    return _client.parse(
      response,
      (payload) => payload == null
          ? null
          : LiveTrackMetadata.fromJson(payload as Map<String, dynamic>),
    );
  }

  Future<LiveTrackResult> getLiveTrack(ActiveRoute route) async {
    final response = await _client.get<dynamic>(
      '/getlivetrack',
      queryParameters: <String, dynamic>{
        'route_id': route.routeId,
        'route_track_id': route.routeTrackId,
      },
      // The tracker answers 500 with this while a run has no positions.
      options: Options(
        extra: const <String, dynamic>{
          'expected_error': 'Redis value is not a list or is empty.',
        },
      ),
    );
    if (response.statusCode == 201) return const LiveTrackEnded();
    if (response.statusCode == 204) return const LiveTrackNone();
    return _client.parse(
      response,
      (payload) => payload == null
          ? const LiveTrackNone()
          : LiveTrackData(LiveTrack.fromJson(payload as Map<String, dynamic>)),
    );
  }
}
