import 'package:attendance/attendance.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';

class ClassAttendanceStatCard extends StatelessWidget {
  const ClassAttendanceStatCard({
    required this.stat,
    required this.onTap,
    super.key,
  });

  final ClassAttendanceStat stat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = stat.percent >= 85
        ? Colors.green
        : stat.percent >= 60
        ? Colors.orange
        : Colors.red;
    return Card(
      child: ListTile(
        onTap: onTap,
        title: Text('Standard ${stat.standard} - Section ${stat.section}'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                if (stat.period.isNotEmpty) 'Period ${stat.period}',
                stat.date.toDisplayDay(),
              ].join(' • '),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: stat.total > 0 ? stat.presentees / stat.total : 0,
              color: color,
            ),
            const SizedBox(height: 8),
            Text(
              'Total ${stat.total} • Present ${stat.presentees} • '
              'Absent ${stat.absentees}',
            ),
          ],
        ),
        trailing: Text(
          '${stat.percent.round()}%',
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
