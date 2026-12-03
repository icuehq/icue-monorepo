import 'package:attendance/attendance.dart';

class ClassAttendanceDetailsArgs {
  const ClassAttendanceDetailsArgs({
    required this.classId,
    required this.standard,
    required this.section,
    required this.period,
  });

  final int classId;
  final String standard;
  final String section;
  final AttendanceReportPeriod period;
}
