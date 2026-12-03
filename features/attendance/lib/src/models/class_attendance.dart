import 'package:icue_ui/icue_ui.dart';

/// The day, month or date range a class attendance report covers.
class AttendanceReportPeriod {
  const AttendanceReportPeriod.day(DateTime date)
    : mode = 'bydate',
      from = date,
      to = null,
      month = null,
      year = null;

  /// [month] is `01`–`12`.
  const AttendanceReportPeriod.month(String this.month, String this.year)
    : mode = 'bymonth',
      from = null,
      to = null;

  const AttendanceReportPeriod.range(DateTime this.from, DateTime this.to)
    : mode = 'byperiod',
      month = null,
      year = null;

  final String mode;
  final DateTime? from;
  final DateTime? to;
  final String? month;
  final String? year;

  Map<String, dynamic> toJson() => {
    'ReportMode': mode,
    'FromDate': ?from?.toUsDate(),
    'ToDate': ?to?.toUsDate(),
    'Month': ?month,
    'Year': ?year,
  };

  String get label => switch (mode) {
    'bymonth' => 'Month: $month/$year',
    'byperiod' => '${from!.toDisplayDate()} – ${to!.toDisplayDate()}',
    _ => 'Date: ${from!.toDisplayDate()}',
  };
}

/// One page of a report and the number of rows across all pages.
class AttendancePage<T> {
  const AttendancePage({this.items = const [], this.total = 0});

  factory AttendancePage.fromJson(
    dynamic data,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final body = data is Map ? data : const <String, dynamic>{};
    final rows = body['data'];
    final items = [
      if (rows is List)
        for (final row in rows.whereType<Map<String, dynamic>>()) fromJson(row),
    ];
    final metadata = body['metadata'];
    final total = metadata is Map ? metadata['total'] : null;
    return AttendancePage(
      items: items,
      total: total is num ? total.toInt() : items.length,
    );
  }

  final List<T> items;
  final int total;

  bool get hasMore => items.length < total;

  /// This page followed by [next].
  AttendancePage<T> followedBy(AttendancePage<T> next) =>
      AttendancePage(items: [...items, ...next.items], total: next.total);
}

/// Attendance totals of one class section.
class ClassAttendanceStat {
  const ClassAttendanceStat({
    this.classId,
    this.standard = '',
    this.section = '',
    this.period = '',
    this.date = '',
    this.total = 0,
    this.presentees = 0,
    this.absentees = 0,
    this.percent = 0,
  });

  factory ClassAttendanceStat.fromJson(Map<String, dynamic> json) =>
      ClassAttendanceStat(
        classId: (json['ClassId'] as num?)?.toInt(),
        standard: json['Standard']?.toString() ?? '',
        section: json['Section']?.toString() ?? '',
        period: json['Period']?.toString() ?? '',
        date: json['Date']?.toString() ?? '',
        total: (json['Total'] as num?)?.toInt() ?? 0,
        presentees: (json['Presentees'] as num?)?.toInt() ?? 0,
        absentees: (json['Absentees'] as num?)?.toInt() ?? 0,
        percent: (json['AttdPercent'] as num?)?.toDouble() ?? 0,
      );

  final int? classId;
  final String standard;
  final String section;
  final String period;
  final String date;
  final int total;
  final int presentees;
  final int absentees;
  final double percent;
}

/// One student's attendance entry.
class ClassAttendanceRecord {
  const ClassAttendanceRecord({
    this.studentName = '',
    this.admissionNumber = '',
    this.period = '',
    this.time = '',
    this.status = '',
    this.attendedBy = '',
    this.mode = '',
  });

  factory ClassAttendanceRecord.fromJson(Map<String, dynamic> json) =>
      ClassAttendanceRecord(
        studentName: json['StudentName']?.toString() ?? '',
        admissionNumber: json['AdmissionNumber']?.toString() ?? '',
        period: json['Period']?.toString() ?? '',
        time: json['Time']?.toString() ?? '',
        status: json['Status']?.toString() ?? '',
        attendedBy: json['AttendedBy']?.toString() ?? '',
        mode: json['AttdMode']?.toString() ?? '',
      );

  final String studentName;
  final String admissionNumber;
  final String period;
  final String time;
  final String status;
  final String attendedBy;
  final String mode;

  bool get isPresent => status.toUpperCase() == 'P';
}
