import 'package:api_client/api_client.dart';
import 'package:home_assignments/src/models/home_assignment.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class HomeAssignmentService {
  const HomeAssignmentService(this._apiClient);

  final ApiClient _apiClient;

  Future<HomeAssignmentResponse> getAssignments(
    Map<String, dynamic> filter,
  ) async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/getHomeAssignments',
      data: filter,
    );
    return _apiClient.parse(
      response,
      (data) => HomeAssignmentResponse.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<DocumentImagesResponse> getImages(List<String> documentIds) async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/getImagesByDocumentIds',
      data: <String, dynamic>{'DocumentIds': documentIds},
    );
    return _apiClient.parse(
      response,
      (data) => DocumentImagesResponse.fromJson(data as Map<String, dynamic>),
    );
  }

  /// Returns whether the homework was saved, with the server's message.
  Future<({bool saved, String message})> create(FormData form) async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/createHomeWorksWithFiles',
      data: form,
    );
    return _apiClient.parse(response, (data) {
      final body = data is Map ? data : const <dynamic, dynamic>{};
      return (
        saved: body['err'] != true,
        message: body['message']?.toString() ?? '',
      );
    });
  }
}
