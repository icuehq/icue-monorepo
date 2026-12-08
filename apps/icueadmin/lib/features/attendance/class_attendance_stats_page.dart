import 'dart:async';

import 'package:attendance/attendance.dart';
import 'package:auth/auth.dart';
import 'package:go_router/go_router.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:icueadmin/di/injection.dart';
import 'package:icueadmin/features/attendance/class_attendance_details_args.dart';
import 'package:icueadmin/features/attendance/widgets/attendance_report_list.dart';
import 'package:icueadmin/features/attendance/widgets/class_attendance_filters.dart';
import 'package:icueadmin/features/attendance/widgets/class_attendance_stat_card.dart';
import 'package:icueadmin/routing/app_routes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ClassAttendanceStatsPage extends StatefulWidget {
  const ClassAttendanceStatsPage({super.key});

  @override
  State<ClassAttendanceStatsPage> createState() =>
      _ClassAttendanceStatsPageState();
}

class _ClassAttendanceStatsPageState extends State<ClassAttendanceStatsPage> {
  AttendanceReportPeriod _period = AttendanceReportPeriod.day(DateTime.now());
  int? _classId;
  String? _section;
  late final AttendanceReport<ClassAttendanceStat> _report =
      getIt<ClassAttendanceProvider>().stats(
        () => (period: _period, classId: _classId, section: _section),
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      if (auth.assignedEntityClasses.isEmpty) {
        unawaited(auth.getAssignedEntities(forAttendance: true));
      }
      unawaited(_report.load());
    });
  }

  @override
  void dispose() {
    _report.dispose();
    super.dispose();
  }

  void _filter(VoidCallback change) {
    setState(change);
    _report.clear();
    unawaited(_report.load());
  }

  void _openDetails(ClassAttendanceStat stat) {
    final classes = context.read<AuthProvider>().assignedEntityClasses;
    final classId =
        stat.classId ??
        classes
            .where(
              (item) =>
                  item.standard.toLowerCase() == stat.standard.toLowerCase(),
            )
            .firstOrNull
            ?.classId;
    if (classId == null) {
      IcueToast.error(context, 'This class is not assigned to you.');
      return;
    }
    unawaited(
      context.push(
        AppRoutes.classAttendanceDetails,
        extra: ClassAttendanceDetailsArgs(
          classId: classId,
          standard: stat.standard,
          section: stat.section,
          period: _period,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Class Attendance Stats')),
      body: Column(
        children: [
          ClassAttendanceFilters(
            classes: context.watch<AuthProvider>().assignedEntityClasses,
            period: _period,
            classId: _classId,
            section: _section,
            onPeriodChanged: (period) => _filter(() => _period = period),
            onClassChanged: (classId) => _filter(() {
              _classId = classId;
              _section = null;
            }),
            onSectionChanged: (section) => _filter(() => _section = section),
          ),
          Expanded(
            child: AttendanceReportList<ClassAttendanceStat>(
              report: _report,
              emptyMessage: 'No attendance statistics found for this filter.',
              itemBuilder: (stat) => ClassAttendanceStatCard(
                stat: stat,
                onTap: () => _openDetails(stat),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
