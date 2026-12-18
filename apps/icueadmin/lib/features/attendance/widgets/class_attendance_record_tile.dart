import 'package:attendance/attendance.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

class ClassAttendanceRecordTile extends StatelessWidget {
  const ClassAttendanceRecordTile({required this.record, super.key});

  final ClassAttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    final color = record.isPresent ? Colors.green : Colors.red;
    return Card(
      child: ListTile(
        title: Text(record.studentName),
        subtitle: Text(
          [
            if (record.admissionNumber.isNotEmpty)
              'Adm: ${record.admissionNumber}',
            if (record.period.isNotEmpty) 'Period ${record.period}',
            if (record.time.isNotEmpty) record.time.toDisplayTime(),
            if (record.mode.isNotEmpty) record.mode,
            if (record.attendedBy.isNotEmpty) 'By ${record.attendedBy}',
          ].join(' • '),
        ),
        trailing: Text(
          record.isPresent ? 'PRESENT' : 'ABSENT',
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
