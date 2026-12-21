import 'dart:async';

import 'package:announcements/announcements.dart';
import 'package:api_client/api_client.dart';
import 'package:attendance/attendance.dart';
import 'package:auth/auth.dart';
import 'package:drivers/drivers.dart';
import 'package:drop_boarding/drop_boarding.dart';
import 'package:expenses/expenses.dart';
import 'package:facility_management/facility_management.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:gatepass/gatepass.dart';
import 'package:go_router/go_router.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:icueadmin/analytics/app_events.dart';
import 'package:icueadmin/di/injection.dart';
import 'package:icueadmin/features/splash/app_bootstrap.dart';
import 'package:icueadmin/routing/app_router.dart';
import 'package:inventory/inventory.dart';
import 'package:invites/invites.dart';
import 'package:logbook/logbook.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:reports/reports.dart';
import 'package:routes/routes.dart';
import 'package:school_library/school_library.dart';
import 'package:tracking/tracking.dart';
import 'package:vehicles/vehicles.dart';

void main() {
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  // Env is a compile-time define, so it's safe to resolve before bootstrap.
  final env = ApiEnvironment.fromEnvironment();
  runApp(
    AppBootstrap(
      environment: env,
      builder: (connectivity) =>
          IcueAdminApp(environment: env, connectivity: connectivity),
    ),
  );
}

class IcueAdminApp extends StatefulWidget {
  const IcueAdminApp({
    required this.environment,
    required this.connectivity,
    super.key,
  });

  final ApiEnvironment environment;
  final IcueConnectivityService connectivity;

  @override
  State<IcueAdminApp> createState() => _IcueAdminAppState();
}

class _IcueAdminAppState extends State<IcueAdminApp> {
  late final AuthProvider _authProvider;
  late final DriverProvider _driverProvider;
  late final InventoryProvider _inventoryProvider;
  late final StockProvider _stockProvider;
  late final ProcurementProvider _procurementProvider;
  late final AssetsProvider _assetsProvider;
  late final InsightsProvider _insightsProvider;
  late final LibraryProvider _libraryProvider;
  late final VehicleProvider _vehicleProvider;
  late final RoutesProvider _routesProvider;
  late final AnnouncementsProvider _announcementsProvider;
  late final ExpenseProvider _expenseProvider;
  late final FacilityProvider _facilityProvider;
  late final LogBookProvider _logBookProvider;
  late final ReportsProvider _reportsProvider;
  late final GatePassProvider _gatePassProvider;
  late final InvitesProvider _invitesProvider;
  late final TrackingProvider _trackingProvider;
  late final DropBoardingProvider _dropBoardingProvider;
  late final AttendanceProvider _attendanceProvider;
  late final GoRouter _router;
  int? _trackedUserId;
  int? _trackedBranchId;
  StreamSubscription<String>? _tokenSub;

  @override
  void initState() {
    super.initState();
    _authProvider = getIt<AuthProvider>();
    _driverProvider = getIt<DriverProvider>();
    _inventoryProvider = getIt<InventoryProvider>();
    _stockProvider = getIt<StockProvider>();
    _procurementProvider = getIt<ProcurementProvider>();
    _assetsProvider = getIt<AssetsProvider>();
    _insightsProvider = getIt<InsightsProvider>();
    _libraryProvider = getIt<LibraryProvider>();
    _vehicleProvider = getIt<VehicleProvider>();
    _routesProvider = getIt<RoutesProvider>();
    _announcementsProvider = getIt<AnnouncementsProvider>();
    _expenseProvider = getIt<ExpenseProvider>();
    _facilityProvider = getIt<FacilityProvider>();
    _logBookProvider = getIt<LogBookProvider>();
    _reportsProvider = getIt<ReportsProvider>();
    _gatePassProvider = getIt<GatePassProvider>();
    _invitesProvider = getIt<InvitesProvider>();
    _trackingProvider = getIt<TrackingProvider>();
    _dropBoardingProvider = getIt<DropBoardingProvider>();
    _attendanceProvider = getIt<AttendanceProvider>();
    // Seed so a restored session isn't logged as a fresh login.
    _trackedUserId = _authProvider.user?.id;
    _trackedBranchId = _authProvider.selectedBranch?.id;
    _authProvider.addListener(_syncFirebaseUser);
    _syncFirebaseUser();
    _router = createRouter(
      authProvider: _authProvider,
      environment: widget.environment,
    );
    // Restored session: login-time prompt won't fire, so ask here.
    if (_authProvider.user != null) {
      unawaited(NotificationService.instance.requestPermission());
      unawaited(_registerPushToken());
    }
    unawaited(
      NotificationService.instance.init(
        // Backend sends the target path as data['route'].
        onTap: (data) {
          final route = data['route'];
          if (route is String && route.startsWith('/')) {
            _router.go(route);
          } else {
            _router.go('/');
          }
        },
      ),
    );
    _tokenSub = NotificationService.instance.onTokenRefresh.listen(
      _authProvider.registerPushToken,
    );
  }

  Future<void> _registerPushToken() async {
    final token = await NotificationService.instance.token;
    if (token != null) await _authProvider.registerPushToken(token);
  }

  /// Tags crash reports and analytics events with the signed-in user (cleared on logout).
  void _syncFirebaseUser() {
    final user = _authProvider.user;
    _libraryProvider.scopeTo(
      userId: user?.id.toString(),
      restricted: _authProvider.isAssignedLibrariesOnly,
    );
    _inventoryProvider.scopeTo(
      userId: user?.id.toString(),
      restricted: _authProvider.isAssignedStoresOnly,
    );
    final branch = _authProvider.selectedBranch;
    if (user?.id != _trackedUserId ||
        (branch != null && branch.id != _trackedBranchId)) {
      // Another user or branch: drop everything loaded for the previous one.
      _libraryProvider.clearSession();
      _inventoryProvider.clearSession();
      _stockProvider.clearSession();
      _procurementProvider.clearSession();
      _assetsProvider.clearSession();
      _insightsProvider.clearSession();
      _invitesProvider.clearSession();
    }
    if (user?.id != _trackedUserId) {
      if (user == null) {
        track(AppEvents.logout);
      } else {
        AnalyticsService.instance.logLogin('otp');
        unawaited(NotificationService.instance.requestPermission());
        unawaited(_registerPushToken());
      }
    }
    if (branch != null && branch.id != _trackedBranchId) {
      track(AppEvents.branchSelected);
    }
    _trackedUserId = user?.id;
    _trackedBranchId = branch?.id;
    CrashlyticsService.instance.setUser(
      id: user == null ? null : '${user.id}',
      organizationId: user == null ? null : '${user.organizationId}',
      zoneId: user == null ? null : '${user.zoneId}',
      // Zonal admins pick a branch; fall back to the user's own otherwise.
      branchId: user == null ? null : '${branch?.id ?? user.branchId}',
      schoolName: branch?.schoolName ?? user?.schoolName,
    );
    AnalyticsService.instance.setUser(
      id: user == null ? null : '${user.id}',
      properties: {
        'organization_id': '${user?.organizationId}',
        'zone_id': '${user?.zoneId}',
        'branch_id': '${branch?.id ?? user?.branchId}',
        'school_name': branch?.schoolName ?? user?.schoolName,
      },
    );
  }

  @override
  void dispose() {
    _authProvider.removeListener(_syncFirebaseUser);
    unawaited(_tokenSub?.cancel());
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        ChangeNotifierProvider<DriverProvider>.value(value: _driverProvider),
        ChangeNotifierProvider<InventoryProvider>.value(
          value: _inventoryProvider,
        ),
        ChangeNotifierProvider<StockProvider>.value(value: _stockProvider),
        ChangeNotifierProvider<ProcurementProvider>.value(
          value: _procurementProvider,
        ),
        ChangeNotifierProvider<AssetsProvider>.value(value: _assetsProvider),
        ChangeNotifierProvider<InsightsProvider>.value(
          value: _insightsProvider,
        ),
        ChangeNotifierProvider<LibraryProvider>.value(value: _libraryProvider),
        ChangeNotifierProvider<VehicleProvider>.value(value: _vehicleProvider),
        ChangeNotifierProvider<RoutesProvider>.value(value: _routesProvider),
        ChangeNotifierProvider<AnnouncementsProvider>.value(
          value: _announcementsProvider,
        ),
        ChangeNotifierProvider<ExpenseProvider>.value(value: _expenseProvider),
        ChangeNotifierProvider<FacilityProvider>.value(
          value: _facilityProvider,
        ),
        ChangeNotifierProvider<LogBookProvider>.value(value: _logBookProvider),
        ChangeNotifierProvider<ReportsProvider>.value(value: _reportsProvider),
        ChangeNotifierProvider<GatePassProvider>.value(
          value: _gatePassProvider,
        ),
        ChangeNotifierProvider<InvitesProvider>.value(value: _invitesProvider),
        ChangeNotifierProvider<TrackingProvider>.value(
          value: _trackingProvider,
        ),
        ChangeNotifierProvider<DropBoardingProvider>.value(
          value: _dropBoardingProvider,
        ),
        ChangeNotifierProvider<AttendanceProvider>.value(
          value: _attendanceProvider,
        ),
      ],
      child: MaterialApp.router(
        title: 'iCue Admin',
        debugShowCheckedModeBanner: false,
        theme: IcueTheme.forEnvironment(isProd: widget.environment.isProd),
        routerConfig: _router,
        builder: (context, child) => IcueAppSafeArea(
          child: _SelectableApp(
            child: IcueConnectivityBanner(
              service: widget.connectivity,
              child: child!,
            ),
          ),
        ),
      ),
    );
  }
}

/// Makes all text selectable. `SelectionArea` needs an [Overlay] ancestor,
/// which `MaterialApp.builder` does not provide, so it gets its own.
class _SelectableApp extends StatefulWidget {
  const _SelectableApp({required this.child});

  final Widget child;

  @override
  State<_SelectableApp> createState() => _SelectableAppState();
}

class _SelectableAppState extends State<_SelectableApp> {
  late final OverlayEntry _entry = OverlayEntry(
    builder: (context) => SelectionArea(child: widget.child),
  );

  @override
  void didUpdateWidget(_SelectableApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    _entry.markNeedsBuild();
  }

  @override
  void dispose() {
    _entry
      ..remove()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Overlay(initialEntries: [_entry]);
}
