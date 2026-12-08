import 'package:auth/auth.dart';
import 'package:go_router/go_router.dart';
import 'package:inventory/inventory.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/home_screen.dart';
import 'package:portal/host_session/host_session.dart';
import 'package:portal/login_screen.dart';
import 'package:routes/routes.dart';
import 'package:school_library/school_library.dart';

const _loginPath = '/login';
const _homePath = '/';

GoRouter createRouter(AuthProvider authProvider) => GoRouter(
  refreshListenable: authProvider,
  redirect: (context, state) {
    final signedIn = authProvider.user != null;
    final atLogin = state.matchedLocation == _loginPath;
    if (!signedIn) {
      // Inside the host web app the host owns sign-in; no-op elsewhere.
      leaveToHost();
      return atLogin ? null : _loginPath;
    }
    // Inside the host web app its dashboard is the home page, not ours.
    if (state.matchedLocation == _homePath) leaveToHost();
    return atLogin ? _homePath : null;
  },
  routes: [
    GoRoute(path: _loginPath, builder: (_, _) => const LoginScreen()),
    GoRoute(
      path: _homePath,
      // Blank while the browser leaves for the host's dashboard.
      builder: (_, _) =>
          isMountedInHost ? const Scaffold() : const HomeScreen(),
    ),
    ...inventoryRoutes(),
    ...libraryRoutes(),
    ...routeAlignmentRoutes(),
  ],
);
