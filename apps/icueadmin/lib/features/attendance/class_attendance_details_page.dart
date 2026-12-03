import 'dart:async';

import 'package:attendance/attendance.dart';
import 'package:icueadmin/di/injection.dart';
import 'package:icueadmin/features/attendance/class_attendance_details_args.dart';
import 'package:icueadmin/features/attendance/widgets/attendance_report_list.dart';
import 'package:icueadmin/features/attendance/widgets/class_attendance_record_tile.dart';
import 'package:material_ui/material_ui.dart';

class ClassAttendanceDetailsPage extends StatefulWidget {
  const ClassAttendanceDetailsPage({required this.args, super.key});

  final ClassAttendanceDetailsArgs args;

  @override
  State<ClassAttendanceDetailsPage> createState() =>
      _ClassAttendanceDetailsPageState();
}

class _ClassAttendanceDetailsPageState
    extends State<ClassAttendanceDetailsPage> {
  static const _statuses = {'': 'All', 'P': 'Present', 'A': 'Absent'};

  String _status = '';
  late final AttendanceReport<ClassAttendanceRecord> _report =
      getIt<ClassAttendanceProvider>().records(
        period: widget.args.period,
        classId: widget.args.classId,
        section: widget.args.section,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_report.load());
    });
  }

  @override
  void dispose() {
    _report.dispose();
    super.dispose();
  }

  void _select(String status) {
    setState(() => _status = status);
    if (_report.page(status) == null) unawaited(_report.load(status));
  }

  String _label(String status) {
    final total = _report.page(status)?.total;
    return total == null ? _statuses[status]! : '${_statuses[status]} ($total)';
  }

  @override
  Widget build(BuildContext context) {
    final args = widget.args;
    return Scaffold(
      appBar: AppBar(
        title: Text('Standard ${args.standard} - Sec ${args.section}'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(args.period.label),
          ),
          ListenableBuilder(
            listenable: _report,
            builder: (_, _) => Wrap(
              spacing: 8,
              children: [
                for (final status in _statuses.keys)
                  ChoiceChip(
                    label: Text(_label(status)),
                    selected: _status == status,
                    onSelected: (_) => _select(status),
                  ),
              ],
            ),
          ),
          Expanded(
            child: AttendanceReportList<ClassAttendanceRecord>(
              report: _report,
              filterKey: _status,
              emptyMessage: 'No student attendance records found.',
              itemBuilder: (record) =>
                  ClassAttendanceRecordTile(record: record),
            ),
          ),
        ],
      ),
    );
  }
}
