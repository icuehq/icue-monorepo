import 'package:api_client/api_client.dart';
import 'package:injectable/injectable.dart';

/// A 2xx flag plus the decoded body; exam endpoints answer in several shapes.
typedef ExamReply = ({bool ok, dynamic body});

@lazySingleton
class ExamService {
  const ExamService(this._apiClient);

  final ApiClient _apiClient;

  Future<ExamReply> post(String path, Map<String, dynamic> data) async {
    final response = await _apiClient.post<dynamic>(path, data: data);
    final status = response.statusCode;
    return (
      ok: status == 200 || status == 201,
      body: _apiClient.parse<dynamic>(response, (body) => body),
    );
  }
}
