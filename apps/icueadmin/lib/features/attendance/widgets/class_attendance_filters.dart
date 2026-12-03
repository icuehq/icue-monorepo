import 'package:attendance/attendance.dart';
import 'package:auth/auth.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Period, class and section pickers of the class attendance statistics.
class ClassAttendanceFilters extends StatelessWidget {
  const ClassAttendanceFilters({
    required this.classes,
    required this.period,
    required this.classId,
    required this.section,
    required this.onPeriodChanged,
    required this.onClassChanged,
    required this.onSectionChanged,
    super.key,
  });

  final List<AssignedEntityClass> classes;
  final AttendanceReportPeriod period;
  final int? classId;
  final String? section;
  final ValueChanged<AttendanceReportPeriod> onPeriodChanged;
  final ValueChanged<int?> onClassChanged;
  final ValueChanged<String?> onSectionChanged;

  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  Future<void> _pickPeriod(BuildContext context) async {
    final result = await IcueDateFilterModal.show(
      context,
      initialMode: switch (period.mode) {
        'bymonth' => IcueFilterMode.byMonth,
        'byperiod' => IcueFilterMode.byRange,
        _ => IcueFilterMode.byDate,
      },
      initialDate: period.from,
      initialMonth: period.month,
      initialYear: period.year,
      initialRange: period.to == null
          ? null
          : DateTimeRange(start: period.from!, end: period.to!),
    );
    if (result == null) return;
    switch (result.mode) {
      case IcueFilterMode.byDate:
        onPeriodChanged(AttendanceReportPeriod.day(result.date!));
      case IcueFilterMode.byMonth:
        final month = _monthNames.indexOf(result.month!) + 1;
        onPeriodChanged(
          AttendanceReportPeriod.month('$month'.padLeft(2, '0'), result.year!),
        );
      case IcueFilterMode.byRange:
        if (result.range case final range?) {
          onPeriodChanged(AttendanceReportPeriod.range(range.start, range.end));
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections =
        classes
            .where((item) => item.classId == classId)
            .firstOrNull
            ?.sections ??
        const <String>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: () => _pickPeriod(context),
            icon: const Icon(Icons.calendar_today_rounded, size: 16),
            label: Text(period.label),
          ),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButton<int?>(
                  value: classId,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(child: Text('All classes')),
                    for (final item in classes)
                      DropdownMenuItem(
                        value: item.classId,
                        child: Text(item.standard),
                      ),
                  ],
                  onChanged: onClassChanged,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: DropdownButton<String?>(
                  value: section,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(child: Text('All sections')),
                    for (final name in sections)
                      DropdownMenuItem(
                        value: name,
                        child: Text('Section $name'),
                      ),
                  ],
                  onChanged: onSectionChanged,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
