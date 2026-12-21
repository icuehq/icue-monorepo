import 'package:facility_management/src/models/facility_task_status.dart';
import 'package:facility_management/src/models/json_values.dart';

/// Full details of one cleaning task.
class CleaningTask {
  const CleaningTask({
    this.id,
    this.scheduleId,
    this.cleaningTemplateId,
    this.facilityId,
    this.facilityTypeId,
    this.zoneId,
    this.branchId,
    this.updatedBy,
    this.scheduleName,
    this.templateVersion,
    this.assignedRole,
    this.assignedUser,
    this.scheduledDate,
    this.scheduledStartTime,
    this.scheduledEndTime,
    this.checklistSnapshot = const [],
    this.checklistResults = const [],
    this.beforePhotos = const [],
    this.afterPhotos = const [],
    this.status,
    this.createdBy,
    this.createdDate,
    this.updatedDate,
    this.startedAt,
    this.startedBy,
    this.completedAt,
    this.completedBy,
    this.completionRemarks,
    this.failedAt,
    this.failedBy,
    this.failureRemarks,
    this.skippedAt,
    this.skippedBy,
    this.skipRemarks,
  });

  factory CleaningTask.fromJson(Map<String, dynamic> json) => CleaningTask(
    id: asInt(json['Id']),
    scheduleId: asInt(json['ScheduleId']),
    cleaningTemplateId: asInt(json['CleaningTemplateId']),
    facilityId: asInt(json['FacilityId']),
    facilityTypeId: asInt(json['FacilityTypeId']),
    zoneId: asInt(json['ZoneId']),
    branchId: asInt(json['BranchId']),
    updatedBy: asString(json['UpdatedBy']),
    scheduleName: asString(json['ScheduleName']),
    templateVersion: asInt(json['TemplateVersion']),
    assignedRole: asString(json['AssignedRole']),
    assignedUser: asString(json['AssignedUser']),
    scheduledDate: asDate(json['ScheduledDate']),
    scheduledStartTime: asString(json['ScheduledStartTime']),
    scheduledEndTime: asString(json['ScheduledEndTime']),
    checklistSnapshot: parseChecklist(json['ChecklistSnapshot']),
    checklistResults: asList(json['ChecklistResults']),
    beforePhotos: asList(json['BeforePhotos']),
    afterPhotos: asList(json['AfterPhotos']),
    status: asString(json['Status']),
    createdBy: asString(json['CreatedBy']),
    createdDate: asDate(json['CreatedDate']),
    updatedDate: asDate(json['UpdatedDate']),
    startedAt: asDate(json['StartedAt']),
    startedBy: asString(json['StartedBy']),
    completedAt: asDate(json['CompletedAt']),
    completedBy: asString(json['CompletedBy']),
    completionRemarks: asString(json['CompletionRemarks']),
    failedAt: asDate(json['FailedAt']),
    failedBy: asString(json['FailedBy']),
    failureRemarks: asString(json['FailureRemarks']),
    skippedAt: asDate(json['SkippedAt']),
    skippedBy: asString(json['SkippedBy']),
    skipRemarks: asString(json['SkipRemarks']),
  );

  static List<ChecklistSnapshot> parseChecklist(Object? value) => [
    for (final item in asList(value))
      if (asMap(item) case final map?) ChecklistSnapshot.fromJson(map),
  ];

  final int? id;
  final int? scheduleId;
  final int? cleaningTemplateId;
  final int? facilityId;
  final int? facilityTypeId;
  final int? zoneId;
  final int? branchId;
  final String? updatedBy;
  final String? scheduleName;
  final int? templateVersion;
  final String? assignedRole;
  final String? assignedUser;
  final DateTime? scheduledDate;
  final String? scheduledStartTime;
  final String? scheduledEndTime;
  final List<ChecklistSnapshot> checklistSnapshot;
  final List<dynamic> checklistResults;
  final List<dynamic> beforePhotos;
  final List<dynamic> afterPhotos;
  final String? status;
  final String? createdBy;
  final DateTime? createdDate;
  final DateTime? updatedDate;
  final DateTime? startedAt;
  final String? startedBy;
  final DateTime? completedAt;
  final String? completedBy;
  final String? completionRemarks;
  final DateTime? failedAt;
  final String? failedBy;
  final String? failureRemarks;
  final DateTime? skippedAt;
  final String? skippedBy;
  final String? skipRemarks;

  FacilityTaskStatus get taskStatus => FacilityTaskStatus.fromString(status);

  CleaningTask copyWith({
    String? status,
    List<dynamic>? checklistResults,
    List<dynamic>? beforePhotos,
    List<dynamic>? afterPhotos,
    String? skipRemarks,
    DateTime? skippedAt,
  }) => CleaningTask(
    id: id,
    scheduleId: scheduleId,
    cleaningTemplateId: cleaningTemplateId,
    facilityId: facilityId,
    facilityTypeId: facilityTypeId,
    zoneId: zoneId,
    branchId: branchId,
    updatedBy: updatedBy,
    scheduleName: scheduleName,
    templateVersion: templateVersion,
    assignedRole: assignedRole,
    assignedUser: assignedUser,
    scheduledDate: scheduledDate,
    scheduledStartTime: scheduledStartTime,
    scheduledEndTime: scheduledEndTime,
    checklistSnapshot: checklistSnapshot,
    checklistResults: checklistResults ?? this.checklistResults,
    beforePhotos: beforePhotos ?? this.beforePhotos,
    afterPhotos: afterPhotos ?? this.afterPhotos,
    status: status ?? this.status,
    createdBy: createdBy,
    createdDate: createdDate,
    updatedDate: updatedDate,
    startedAt: startedAt,
    startedBy: startedBy,
    completedAt: completedAt,
    completedBy: completedBy,
    completionRemarks: completionRemarks,
    failedAt: failedAt,
    failedBy: failedBy,
    failureRemarks: failureRemarks,
    skippedAt: skippedAt ?? this.skippedAt,
    skippedBy: skippedBy,
    skipRemarks: skipRemarks ?? this.skipRemarks,
  );
}

class ChecklistSnapshot {
  const ChecklistSnapshot({
    this.itemId,
    this.name,
    this.description,
    this.required,
  });

  factory ChecklistSnapshot.fromJson(Map<String, dynamic> json) =>
      ChecklistSnapshot(
        itemId: asString(json['ItemId']),
        name: asString(json['Name']),
        description: asString(json['Description']),
        required: json['Required'] as bool?,
      );

  final String? itemId;
  final String? name;
  final String? description;
  final bool? required;
}
