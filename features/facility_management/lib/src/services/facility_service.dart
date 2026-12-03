import 'package:api_client/api_client.dart';
import 'package:facility_management/src/models/cleaning_task_response.dart';
import 'package:facility_management/src/models/facility_task.dart';
import 'package:facility_management/src/models/qr_cleaning_tasks_response.dart';
import 'package:flutter/foundation.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:image/image.dart' as img;
import 'package:injectable/injectable.dart';

/// A rejection the server explained; [message] is safe to show.
class FacilityException implements Exception {
  const FacilityException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Longest side 800 px, JPEG quality 55; unreadable images are sent as they are.
Uint8List compressCleaningPhoto(Uint8List bytes) {
  const maxSide = 800;
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return bytes;
    var resized = decoded;
    if (decoded.width > maxSide || decoded.height > maxSide) {
      resized = decoded.width >= decoded.height
          ? img.copyResize(decoded, width: maxSide)
          : img.copyResize(decoded, height: maxSide);
    }
    return Uint8List.fromList(img.encodeJpg(resized, quality: 55));
  } catch (_) {
    // errors:ok an undecodable photo is uploaded uncompressed
    return bytes;
  }
}

/// Document id -> image URL from any of the shapes `getImagesByDocumentIds` returns.
Map<String, String> parseImageUrls(dynamic data) {
  if (data is Map && data['data'] is Map) {
    return {
      for (final entry in (data['data'] as Map).entries)
        '${entry.key}': '${entry.value}',
    };
  }
  final list = data is Map ? data['Images'] ?? data['data'] : data;
  if (list is! List) return {};
  final urls = <String, String>{};
  for (final item in list.whereType<Map<dynamic, dynamic>>()) {
    final id = item['DocumentId']?.toString() ?? '';
    final url =
        (item['ImageUrl'] ?? item['Url'] ?? item['Image'] ?? item['url'])
            ?.toString() ??
        '';
    if (id.isNotEmpty && url.isNotEmpty) urls[id] = url;
  }
  return urls;
}

/// Facility cleaning endpoints. The branch context is added by `api_client`.
@lazySingleton
class FacilityService {
  const FacilityService(this._apiClient);

  final ApiClient _apiClient;

  Future<List<FacilityTask>> getTasks(DateTime date) async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/listUserCleaningTasks',
      data: <String, dynamic>{
        'ScheduledDate': date.toUsDate(),
        'PageNumber': 1,
        'PageSize': 20,
      },
    );
    return _apiClient.parse(
      response,
      (data) => parseList(_accepted(data)['data'], FacilityTask.fromJson),
    );
  }

  Future<QrCleaningTaskData> getTasksByQrCode({
    required DateTime date,
    required String qrCode,
    required int userId,
    bool? isBasicFacilityMgmt,
  }) async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/getFacilityTasksByQrCode',
      data: <String, dynamic>{
        'ScheduledDate': date.toUsDate(),
        'PageNumber': 1,
        'PageSize': 20,
        'QrCode': qrCode,
        'AssignedUserId': userId,
        'IsBasicFacilityMgmt': ?isBasicFacilityMgmt,
      },
    );
    return _apiClient.parse(
      response,
      (data) => QrCleaningTaskData.fromJson(
        Map<String, dynamic>.from(_accepted(data)['data'] as Map),
      ),
    );
  }

  Future<CleaningTask?> getTask(int id) async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/getCleaningTask',
      data: <String, dynamic>{'Id': id},
    );
    return _apiClient.parse(response, (data) {
      final task = _accepted(data)['data'];
      return task is Map
          ? CleaningTask.fromJson(Map<String, dynamic>.from(task))
          : null;
    });
  }

  /// Runs a task action and returns the server's message, if it sent one.
  Future<String?> postTaskAction(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/$endpoint',
      data: body,
    );
    return _apiClient.parse(
      response,
      (data) => data is Map ? _accepted(data)['message']?.toString() : null,
    );
  }

  /// Compresses and uploads one photo, returning its document ids.
  Future<List<String>> uploadPhoto(Uint8List bytes, String filename) async {
    final compressed = await compute(compressCleaningPhoto, bytes);
    final isPng = filename.toLowerCase().endsWith('.png');
    final response = await _apiClient.post<dynamic>(
      '/v1.0/uploadCleaningTaskPhotos',
      data: FormData.fromMap({
        'Photos': MultipartFile.fromBytes(
          compressed,
          filename: filename,
          contentType: DioMediaType('image', isPng ? 'png' : 'jpeg'),
        ),
      }),
    );
    return _apiClient.parse(response, (data) {
      final list = data is Map ? data['data'] : data;
      if (list is! List) return <String>[];
      return [
        for (final item in list.whereType<Map<dynamic, dynamic>>())
          if (item['DocumentId'] != null) '${item['DocumentId']}',
      ];
    });
  }

  Future<Map<String, String>> getImageUrls(List<String> documentIds) async {
    final response = await _apiClient.post<dynamic>(
      '/v1.0/getImagesByDocumentIds',
      data: <String, dynamic>{'DocumentIds': documentIds},
    );
    return _apiClient.parse(response, parseImageUrls);
  }

  /// The body, unless the server flagged it with `err: true`.
  static Map<String, dynamic> _accepted(dynamic data) {
    final body = Map<String, dynamic>.from(data as Map);
    if (body['err'] == true) {
      throw FacilityException(
        body['message']?.toString() ?? 'The request could not be completed.',
      );
    }
    return body;
  }
}
