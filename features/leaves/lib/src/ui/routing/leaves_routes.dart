import 'package:go_router/go_router.dart';
import 'package:leaves/src/ui/leave_balance_page.dart';
import 'package:leaves/src/ui/leave_request_page.dart';
import 'package:leaves/src/ui/leaves_applied_page.dart';
import 'package:leaves/src/ui/leaves_page.dart';

abstract final class LeaveRoutes {
  static const String leaves = '/leaves';
  static const String balance = '/leaves/balance';
  static const String request = '/leaves/request';
  static const String applied = '/leaves/applied';
}

List<RouteBase> leaveRoutes() => [
  GoRoute(
    name: 'leaves',
    path: LeaveRoutes.leaves,
    builder: (_, _) => const LeavesPage(),
  ),
  GoRoute(
    name: 'leaves.balance',
    path: LeaveRoutes.balance,
    builder: (_, _) => const LeaveBalancePage(),
  ),
  GoRoute(
    name: 'leaves.request',
    path: LeaveRoutes.request,
    builder: (_, _) => const LeaveRequestPage(),
  ),
  GoRoute(
    name: 'leaves.applied',
    path: LeaveRoutes.applied,
    builder: (_, _) => const LeavesAppliedPage(),
  ),
];
