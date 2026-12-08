import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:icue_firebase/icue_firebase.dart';
import 'package:icue_ui/icue_ui.dart';
import 'package:impl/app_firebase_options.dart';
import 'package:impl/bootstrap/splash_page.dart';
import 'package:impl/di/injection.dart';
import 'package:impl/routing/app_navigator.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:local_storage/local_storage.dart';
import 'package:material_ui/material_ui.dart';

/// `Source` value the parent endpoints expect on every request.
const _parentSource = 'parentapp';

/// Shows [SplashPage] while startup tasks run, then builds [builder].
class AppBootstrap extends StatefulWidget {
  const AppBootstrap({
    required this.environment,
    required this.builder,
    super.key,
  });

  final ApiEnvironment environment;
  final Widget Function(IcueConnectivityService connectivity) builder;

  /// Upper bound on the store update check so a slow network can't hold the
  /// splash; Play's immediate (blocking) updates take over the UI themselves.
  static const updateCheckTimeout = Duration(seconds: 5);

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  late Future<IcueConnectivityService> _init = _initialize();

  /// Startup failures show the retry splash and are reported too.
  Future<IcueConnectivityService> _initialize() async {
    errorReporter = logError;
    try {
      return await _start();
    } catch (error, stack) {
      reportError(error, stack, 'AppBootstrap.initialize');
      rethrow;
    }
  }

  Future<IcueConnectivityService> _start() async {
    final connectivity = IcueConnectivityService();
    await Future.wait([
      initFirebase(firebaseOptionsFor(widget.environment)),
      _initLocalStorage(),
      connectivity.init(),
      initializeDateFormatting('en_IN'),
    ]);

    final tokenProvider = getIt<ParentTokenProvider>();
    final apiClient = getIt<ApiClient>()..source = _parentSource;
    final locationClient = getIt<ApiClient>(instanceName: 'location');
    for (final client in [apiClient, locationClient]) {
      client
        ..setTokenProvider(tokenProvider)
        ..isOnline = (() => connectivity.isOnline)
        // Forward unexpected API failures to Crashlytics as non-fatals.
        ..onLogCrash = reportApiError;
    }
    // API failures on the primary client show as a toast over the current page;
    // location polling stays silent (errors surface via the GPS-lost banner/dialog).
    apiClient.onShowErrorMessage = (message) {
      final overlay = rootNavigatorKey.currentState?.overlay;
      if (overlay != null) IcueToast.error(overlay.context, message);
    };
    // A 401 clears the session; the router then redirects to login.
    getIt<ParentTokenProvider>().onSessionExpired = () =>
        unawaited(getIt<ParentAuthProvider>().clearSession());
    assert(apiClient.source == _parentSource);

    // Backfill parentId and refresh student/token state in the background after
    // restoring or migrating a session.
    final auth = getIt<ParentAuthProvider>();
    if (connectivity.isOnline &&
        auth.isSignedIn &&
        auth.selectedStudent != null &&
        auth.parentId == null) {
      unawaited(auth.refreshStudents());
    }

    await getIt<ParentDeviceInfo>().load();
    await IcueAppUpdateService.checkForUpdate().timeout(
      AppBootstrap.updateCheckTimeout,
      onTimeout: () {},
    );
    return connectivity;
  }

  /// Hive must be open before the session is restored so the router can pick
  /// login vs home right away.
  Future<void> _initLocalStorage() async {
    await configureDependencies(widget.environment.name);
    await getIt<StorageService>().init();
    await getIt<ParentSessionStorage>().init();
    getIt<ParentAuthProvider>().restore();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<IcueConnectivityService>(
      future: _init,
      builder: (context, snapshot) {
        if (snapshot.hasData) return widget.builder(snapshot.data!);
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: IcueTheme.forEnvironment(isProd: widget.environment.isProd),
          home: SplashPage(
            error: snapshot.error,
            onRetry: () => setState(() {
              _init = _initialize();
            }),
          ),
        );
      },
    );
  }
}
