import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:facility_management/facility_management.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:icueadmin/dialogs/logout_dialog.dart';
import 'package:icueadmin/features/dashboard/widgets/branch_selector_bar.dart';
import 'package:icueadmin/routing/app_routes.dart';
import 'package:icueadmin/widgets/option_card_tile.dart';
import 'package:inventory/inventory.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_library/school_library.dart';

const Map<String, String> _iconsMap = {
  'layout.trackvehicle': 'assets/dashboard/track-bus.png',
  'layout.fleetannouncement': 'assets/dashboard/announcements.png',
  'layout.routes': 'assets/dashboard/manage-routes.png',
  'layout.fleetdashboard': 'assets/dashboard/fleet.png',
  'layout.repairsandexpenses': 'assets/dashboard/manage-vehicles.png',
  'layout.fuelfilling': 'assets/dashboard/manage-expense.png',
  'layout.reports': 'packages/icue_ui/assets/dashboard/reports.png',
  'layout.drivers': 'assets/dashboard/drivers.png',
  'layout.vehicles': 'assets/dashboard/vehicles.png',
  'layout.logbook': 'assets/dashboard/log-book.png',
  'layout.dropboarding': 'assets/dashboard/student-drop.png',
  'layout.gatepass': 'assets/dashboard/gate-pass.png',
  'layout.fm_mycleaningtasks': 'assets/dashboard/log-book.png',
  'layout.attendance': 'assets/dashboard/attendance.png',
  'layout.classattendance': 'packages/icue_ui/assets/dashboard/reports.png',
  'layout.classattendancestats':
      'packages/icue_ui/assets/dashboard/reports.png',
  'layout.invite': 'assets/dashboard/gate-pass.png',
  'layout.inventory': 'packages/inventory/assets/dashboard/inventory.png',
  'layout.Library': 'packages/school_library/assets/dashboard/library.png',
  'layout.request_items':
      'packages/inventory/assets/dashboard/inventory-issue-requests.png',
};

/// Backend `routeState` id -> app route path. Unknown ids fall through to
/// `ComingSoonPage` via the router's error builder.
const Map<String, String> dashboardRoutePaths = {
  'layout.trackvehicle': AppRoutes.trackBus,
  'layout.fleetannouncement': AppRoutes.postAnnouncement,
  'layout.routes': AppRoutes.manageRoutes,
  'layout.fleetdashboard': AppRoutes.fleetStatus,
  'layout.repairsandexpenses': AppRoutes.repairsExpense,
  'layout.fuelfilling': AppRoutes.manageExpense,
  'layout.reports': AppRoutes.reports,
  'layout.drivers': AppRoutes.drivers,
  'layout.vehicles': AppRoutes.vehicles,
  'layout.logbook': AppRoutes.logBook,
  'layout.dropboarding': AppRoutes.dropBoarding,
  'layout.gatepass': AppRoutes.gatePass,
  'layout.fm_mycleaningtasks': FacilityRoutes.myTasks,
  'layout.attendance': AppRoutes.attendance,
  'layout.classattendance': AppRoutes.classAttendanceStats,
  'layout.classattendancestats': AppRoutes.classAttendanceStats,
  'layout.invite': AppRoutes.invites,
  'layout.inventory': InventoryRoutes.inventory,
  'layout.Library': LibraryRoutes.library,
  'layout.request_items': AppRoutes.requestItem,
};

/// Resolves a backend `routeState` to an app route path case-insensitively.
String? dashboardRouteFor(String routeState) =>
    _forRouteState(dashboardRoutePaths, routeState);

String? _forRouteState(Map<String, String> map, String routeState) {
  final direct = map[routeState];
  if (direct != null) return direct;
  final target = routeState.toLowerCase();
  for (final entry in map.entries) {
    if (entry.key.toLowerCase() == target) return entry.value;
  }
  return null;
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({this.environment, super.key});

  final ApiEnvironment? environment;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) => _initializePage());
  }

  Future<void> _initializePage() async {
    if (!mounted) return;
    unawaited(context.read<AuthProvider>().getAdminAppSettings());
    await context.read<AuthProvider>().getRoleActions();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final userInfo = auth.user;
    final actions = auth.roleActions;
    final isBasicCleaner =
        (auth.appSettings?.facility?.isBasic ?? false) &&
        (userInfo?.roles.any(
              (role) => role.name.trim().toLowerCase() == 'fms_cleaner',
            ) ??
            false);

    return Scaffold(
      backgroundColor: theme.colorScheme.secondary,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: theme.colorScheme.secondary,
        title: Image.asset(
          'assets/logo.png',
          height: 32,
          errorBuilder: (_, _, _) => const Icon(Icons.school, size: 28),
        ),
        actions: [
          IconButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const LogoutDialog(),
            ),
            icon: const Icon(Icons.logout, color: Colors.red),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(120),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Hi ${userInfo?.name ?? ""},\nWelcome back!',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Image.asset(
                  'assets/vase.png',
                  width: 100,
                  height: 100,
                  errorBuilder: (_, _, _) =>
                      const SizedBox(width: 100, height: 100),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const BranchSelectorBar(),
      body: Card(
        clipBehavior: Clip.antiAliasWithSaveLayer,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
        ),
        child: isBasicCleaner
            ? const FacilityCleanerHome()
            : actions.isEmpty && auth.isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: () => context.read<AuthProvider>().getRoleActions(),
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 16,
                  ),
                  itemCount: actions.length,
                  itemBuilder: (context, index) {
                    final item = actions[index];
                    final iconPath = _forRouteState(_iconsMap, item.routeState);
                    return OptionCardTile(
                      title: item.displayName,
                      iconAsset: iconPath,
                      networkIconUrl: item.icon,
                      onTap: () => context.push(
                        dashboardRouteFor(item.routeState) ??
                            '/${item.routeState}',
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
