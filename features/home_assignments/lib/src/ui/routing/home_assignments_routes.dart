import 'package:go_router/go_router.dart';
import 'package:home_assignments/src/ui/create_home_assignment_page.dart';
import 'package:home_assignments/src/ui/home_assignments_page.dart';

abstract final class HomeAssignmentRoutes {
  static const String list = '/home-assignments';
  static const String create = '/home-assignments/create';
}

List<RouteBase> homeAssignmentRoutes() => [
  GoRoute(
    name: 'home-assignments',
    path: HomeAssignmentRoutes.list,
    builder: (_, _) => const HomeAssignmentsPage(),
  ),
  GoRoute(
    name: 'home-assignments.create',
    path: HomeAssignmentRoutes.create,
    builder: (_, _) => const CreateHomeAssignmentPage(),
  ),
];
