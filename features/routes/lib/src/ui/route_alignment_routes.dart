import 'package:go_router/go_router.dart';
import 'package:routes/src/ui/screens/route_alignment_screen.dart';

abstract final class RouteAlignmentRoutes {
  static const alignment = '/route-alignment';
}

List<RouteBase> routeAlignmentRoutes() => [
  GoRoute(
    path: RouteAlignmentRoutes.alignment,
    builder: (context, state) => const RouteAlignmentScreen(),
  ),
];
