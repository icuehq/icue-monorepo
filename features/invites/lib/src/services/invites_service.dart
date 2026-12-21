import 'package:api_client/api_client.dart';
import 'package:injectable/injectable.dart';
import 'package:invites/src/models/invite.dart';

@lazySingleton
class InvitesService {
  const InvitesService(this._apiClient);

  final ApiClient _apiClient;

  Future<List<String>> getVisitorTypes() async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/getVisitorTypes',
      data: <String, dynamic>{},
    );
    return _apiClient.parse(
      response,
      (data) => [
        for (final item
            in data is Map<String, dynamic>
                ? data['VisitorTypes'] as List<dynamic>? ?? <dynamic>[]
                : <dynamic>[])
          '$item',
      ],
    );
  }

  Future<List<String>> getPurposeTypes(String visitorType) async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/getPurposeTypes',
      data: <String, dynamic>{'VisitorType': visitorType},
    );
    return _apiClient.parse(
      response,
      (data) => [
        for (final item
            in data is Map<String, dynamic>
                ? data['PurposeTypes'] as List<dynamic>? ?? <dynamic>[]
                : <dynamic>[])
          '$item',
      ],
    );
  }

  Future<List<Invite>> getInvites() async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/getInvites',
      data: <String, dynamic>{},
    );
    return _apiClient.parse(
      response,
      (data) => [
        for (final item in data is List<dynamic> ? data : <dynamic>[])
          if (item is Map<String, dynamic>) Invite.fromJson(item),
      ]..sort((a, b) => b.id.compareTo(a.id)), // newest first
    );
  }

  Future<bool> createInvite(NewInvite invite) async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/createInvite',
      data: invite.toJson(),
    );
    return _apiClient.parse(
      response,
      (data) =>
          data is! Map<String, dynamic> || !(data['err'] as bool? ?? false),
    );
  }
}
