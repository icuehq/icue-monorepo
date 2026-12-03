import 'package:go_router/go_router.dart';
import 'package:icueadmin/routing/app_routes.dart';
import 'package:material_ui/material_ui.dart';

/// Entry point to the class attendance statistics.
class AttendanceStatsBanner extends StatelessWidget {
  const AttendanceStatsBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      color: Theme.of(context).colorScheme.primaryContainer,
      child: ListTile(
        leading: const Icon(Icons.bar_chart_rounded),
        title: const Text('Attendance Statistics & Reports'),
        subtitle: const Text('By date, range or month'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.classAttendanceStats),
      ),
    );
  }
}
