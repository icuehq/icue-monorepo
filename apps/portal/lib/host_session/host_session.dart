import 'dart:convert';

import 'package:auth/auth.dart';
import 'package:portal/host_session/host_browser_stub.dart'
    if (dart.library.js_interop) 'package:portal/host_session/host_browser_web.dart';

/// Path the host web app (icuepro.com) proxies to this app; matches the
/// `--base-href` of the web build.
const hostMountPath = '/f/';

/// sessionStorage key where the host web app keeps its Node login.
const hostSessionKey = 'Sess.SessStorage';

/// Whether this app runs inside the host web app (served under
/// [hostMountPath] through its proxy) and so takes its session from it.
/// Opened directly on the Firebase URL it signs users in itself.
bool get isMountedInHost =>
    isWebMountedAt(hostMountPath) && !isServedByFirebaseHosting;

/// The host web app's signed-in user, or null when it has none.
UserInfo? readHostSession() => isMountedInHost
    ? parseHostSession(readSessionStorage(hostSessionKey))
    : null;

/// Sends the browser to the host web app, which signs the user in.
void leaveToHost() {
  if (isMountedInHost) openInPlace('/');
}

/// Whether [hostUser] is another sign-in or branch than [current]: the
/// session this app shows would then be stale.
bool hostSessionChanged(UserInfo? hostUser, UserInfo? current) =>
    hostUser?.token != current?.token ||
    hostUser?.branchId != current?.branchId;

/// Keeps this app on the host's current sign-in. The host may switch user or
/// branch (or sign out) while this page is in another tab or in the browser's
/// back/forward cache; when the page is shown again in that case it reloads, so
/// nothing of the previous branch stays on screen. Call once the host session
/// is adopted.
void followHostSession(UserInfo? Function() currentUser) {
  if (!isMountedInHost) return;
  onPageShown(() {
    if (hostSessionChanged(readHostSession(), currentUser())) reloadPage();
  });
}

/// Parses the host's stored login response (`LoggedInUser` plus org fields).
UserInfo? parseHostSession(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final session = jsonDecode(raw);
    if (session is! Map<String, dynamic>) return null;
    final loggedInUser = session['LoggedInUser'];
    final token = session['Token'];
    if (loggedInUser is! Map<String, dynamic> || token is! String) return null;
    if (token.isEmpty) return null;
    final user = UserInfo.fromJson({
      ...loggedInUser,
      'Token': token,
      // The host logs in with the school's account, so its name is the school's.
      'SchoolName': loggedInUser['Name'],
      'OrgType': session['OrgType'],
      'TypeOfBusiness': session['TypeOfBusiness'],
    });
    return user.id == 0 ? null : user;
  } on FormatException {
    return null;
  }
}
