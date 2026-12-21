import 'package:facility_management/src/models/facility_task_status.dart';
import 'package:facility_management/src/models/json_values.dart';

/// A scheduled cleaning task as listed by the API.
class FacilityTask {
  const FacilityTask({
    this.id,
    this.facilityId,
    this.scheduleName,
    this.assignedRole,
    this.assignedUser,
    this.scheduledDate,
    this.scheduledStartTime,
    this.scheduledEndTime,
    this.status = '',
    this.facilityPath,
    this.createdBy,
    this.startedAt,
    this.startedBy,
  });

  factory FacilityTask.fromJson(Map<String, dynamic> json) => FacilityTask(
    id: asInt(json['Id']),
    facilityId: asInt(json['FacilityId']),
    scheduleName: asString(json['ScheduleName']),
    assignedRole: asString(json['AssignedRole']),
    assignedUser: asString(json['AssignedUser']),
    scheduledDate: asDate(json['ScheduledDate']),
    scheduledStartTime: asString(json['ScheduledStartTime']),
    scheduledEndTime: asString(json['ScheduledEndTime']),
    status: asString(json['Status']) ?? '',
    facilityPath: asString(json['FacilityPath'] ?? json['facilityPath']),
    createdBy: asString(json['CreatedBy']),
    startedAt: asDate(json['StartedAt']),
    startedBy: asString(json['StartedBy']),
  );

  final int? id;
  final int? facilityId;
  final String? scheduleName;
  final String? assignedRole;
  final String? assignedUser;
  final DateTime? scheduledDate;
  final String? scheduledStartTime;
  final String? scheduledEndTime;
  final String status;
  final String? facilityPath;
  final String? createdBy;
  final DateTime? startedAt;
  final String? startedBy;

  FacilityTaskStatus get taskStatus => FacilityTaskStatus.fromString(status);

  FacilityTask copyWith({String? status, DateTime? startedAt}) => FacilityTask(
    id: id,
    facilityId: facilityId,
    scheduleName: scheduleName,
    assignedRole: assignedRole,
    assignedUser: assignedUser,
    scheduledDate: scheduledDate,
    scheduledStartTime: scheduledStartTime,
    scheduledEndTime: scheduledEndTime,
    status: status ?? this.status,
    facilityPath: facilityPath,
    createdBy: createdBy,
    startedAt: startedAt ?? this.startedAt,
    startedBy: startedBy,
  );
}
