import 'package:api_client/api_client.dart';
import 'package:facility_management/src/models/facility_task.dart';
import 'package:facility_management/src/models/json_values.dart';

/// A scanned location and its tasks.
class QrCleaningTaskData {
  const QrCleaningTaskData({this.facility, this.tasks = const []});

  factory QrCleaningTaskData.fromJson(Map<String, dynamic> json) {
    final facility = asMap(json['facility'] ?? json['Facility']);
    return QrCleaningTaskData(
      facility: facility == null ? null : Facility.fromJson(facility),
      tasks: parseList(json['tasks'] ?? json['Tasks'], FacilityTask.fromJson),
    );
  }

  final Facility? facility;
  final List<FacilityTask> tasks;
}

class Facility {
  const Facility({
    this.name = '',
    this.description = '',
    this.facilityPath = '',
    this.qrCode = '',
  });

  factory Facility.fromJson(Map<String, dynamic> json) => Facility(
    name: asString(json['Name']) ?? '',
    description: asString(json['Description']) ?? '',
    facilityPath: asString(json['FacilityPath'] ?? json['facilityPath']) ?? '',
    qrCode: asString(json['QrCode'] ?? json['QRCode']) ?? '',
  );

  final String name;
  final String description;
  final String facilityPath;
  final String qrCode;
}
