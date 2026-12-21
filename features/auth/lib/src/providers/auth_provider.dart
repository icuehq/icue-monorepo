import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:auth/src/models/app_settings.dart';
import 'package:auth/src/models/assigned_entities.dart';
import 'package:auth/src/models/branch_logo.dart';
import 'package:auth/src/models/branches.dart';
import 'package:auth/src/models/person_types.dart';
import 'package:auth/src/models/role_actions.dart';
import 'package:auth/src/models/role_users.dart';
import 'package:auth/src/models/user_info.dart';
import 'package:auth/src/services/auth_service.dart';
import 'package:auth/src/storage/session_token_provider.dart';
import 'package:auth/src/storage/user_local_storage.dart';
import 'package:auth/src/utils/indian_phone_validator.dart';
import 'package:flutter/foundation.dart';
import 'package:icue_firebase/icue_firebase.dart' show trackFirebaseSignIn;
import 'package:injectable/injectable.dart';

/// Steps in the two-stage authentication flow.
enum AuthStep { requestOtp, verifyOtp, authenticated }

@lazySingleton
class AuthProvider extends ChangeNotifier {
  AuthProvider(
    this._authService,
    this._userLocalStorage,
    SessionTokenProvider sessionTokenProvider,
  ) {
    sessionTokenProvider.onSessionExpired = _handleSessionExpired;
    _initFromStorage();
    if (user == null) {
      restoreSession();
    }
  }

  final AuthService _authService;
  final UserLocalStorage _userLocalStorage;

  // --- State Properties matching existing AuthProvider ---
  UserInfo? user;
  bool loading = false;
  bool otpSent = false;
  List<RoleActions> roleActions = <RoleActions>[];
  List<Branch> branches = <Branch>[];
  Branch? selectedBranch;
  List<PersonType> personTypes = <PersonType>[];
  List<AssignedEntityClass> assignedEntityClasses = <AssignedEntityClass>[];

  AuthStep _step = AuthStep.requestOtp;
  String? _errorMessage;
  String _username = '';
  String? _receivedPin;

  // --- Getters ---
  AuthStep get step => _step;
  bool get isLoading => loading;
  String? get errorMessage => _errorMessage;
  String get username => _username;
  String? get receivedPin => _receivedPin;
  bool get isAuthenticated => user != null && _step == AuthStep.authenticated;

  /// Whether current user is a Fleet Zonal Admin or Fleet Zonal Supervisor.
  bool get isZonalAdminOrSupervisor {
    final roleName = user?.roles.firstOrNull?.name.toLowerCase();
    return roleName == 'fleet_zonaladmin' ||
        roleName == 'fleet_zonalsupervisor';
  }

  /// Whether the signed-in user is a Librarian (lands in the library module).
  bool get isLibrarian =>
      user?.roles.any((role) => role.name.toLowerCase() == 'librarian') ??
      false;

  bool get _isBranchAdmin => user?.isBranchAdmin ?? false;

  /// A librarian who is not a branch admin works only in the libraries assigned to them.
  bool get isAssignedLibrariesOnly => isLibrarian && !_isBranchAdmin;

  /// Whether the signed-in user is a Store Manager (lands in the inventory module).
  bool get isStoreManager =>
      user?.roles.any((role) => role.id == RoleIds.storeManager) ?? false;

  /// A store manager who is not a branch admin works only in the stores assigned to them.
  bool get isAssignedStoresOnly => isStoreManager && !_isBranchAdmin;

  /// Whether user must pick a branch before continuing to the main dashboard.
  bool get needsBranchSelection {
    return isAuthenticated &&
        isZonalAdminOrSupervisor &&
        selectedBranch == null;
  }

  void _initFromStorage() {
    final storedUser = _userLocalStorage.getUser();
    selectedBranch = _userLocalStorage.getSelectedBranch();
    roleActions = _userLocalStorage.getRoleActions();
    personTypes = _userLocalStorage.getPersonTypes();

    if (storedUser != null && storedUser.token.isNotEmpty) {
      user = storedUser;
      _username = storedUser.userName;
      _step = AuthStep.authenticated;
      // Restored Node session: sign in to Firebase if it has no user.
      trackFirebaseSignIn(_authService.ensureFirebaseSession());
    }
  }

  /// Restores active user session asynchronously from local storage.
  Future<void> restoreSession() async {
    final storedUser = await _userLocalStorage.getUserAsync();
    selectedBranch = _userLocalStorage.getSelectedBranch();
    roleActions = _userLocalStorage.getRoleActions();
    personTypes = _userLocalStorage.getPersonTypes();

    if (storedUser != null && storedUser.token.isNotEmpty) {
      user = storedUser;
      _username = storedUser.userName;
      _step = AuthStep.authenticated;
      // Restored Node session: sign in to Firebase if it has no user.
      trackFirebaseSignIn(_authService.ensureFirebaseSession());
      notifyListeners();
    }
  }

  /// Step 1: Requests OTP for [username] against `/v2.0/getloginotp`.
  Future<bool> sendLoginOtp(String rawUsername) async {
    final validationError = IndianPhoneValidator.validate(rawUsername);
    if (validationError != null) {
      _errorMessage = validationError;
      notifyListeners();
      return false;
    }

    loading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final normalizedUsername = IndianPhoneValidator.normalize(rawUsername);
      final response = await _authService.requestOtp(normalizedUsername);

      _username = normalizedUsername;
      _receivedPin = response.pin;
      otpSent = true;
      _step = AuthStep.verifyOtp;
      loading = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      loading = false;
      notifyListeners();
      return false;
    } catch (error, stack) {
      reportError(error, stack, 'AuthProvider.sendLoginOtp');
      _errorMessage =
          'Unable to send OTP. Please check your internet connection.';
      loading = false;
      notifyListeners();
      return false;
    }
  }

  void resetOtpSent() {
    otpSent = false;
    notifyListeners();
  }

  /// Step 2: Verifies OTP and logs in against `/v2.0/login`.
  Future<bool> login({
    required String username,
    required String password,
  }) async {
    loading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _authService.login(
        username: username,
        password: password.trim(),
      );

      user = response;
      resetOtpSent();
      _step = AuthStep.authenticated;

      // If user is zonal admin/supervisor, fetch branches
      if (isZonalAdminOrSupervisor && selectedBranch == null) {
        await getBranchesByZoneId();
      } else {
        await getRoleActions();
      }

      loading = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      if (e is UnauthorizedException || _isGenericUnauthorized(e.message)) {
        _errorMessage = 'Invalid OTP. Please check and try again.';
      } else {
        _errorMessage = e.message;
      }
      loading = false;
      notifyListeners();
      return false;
    } catch (error, stack) {
      reportError(error, stack, 'AuthProvider.login');
      _errorMessage = 'Unable to log in. Please check the OTP and try again.';
      loading = false;
      notifyListeners();
      return false;
    }
  }

  /// Password login against `/v1.0/login` (super admin and portal apps); skips role actions.
  Future<bool> loginWithPassword({
    required String username,
    required String password,
    String source = 'App',
  }) async {
    loading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      user = await _authService.login(
        username: username,
        password: password,
        path: '/v1.0/login',
        source: source,
      );
      _step = AuthStep.authenticated;
      return true;
    } on ApiException catch (e) {
      _errorMessage = e is UnauthorizedException
          ? 'Invalid username or password.'
          : e.message;
      return false;
    } catch (error, stack) {
      reportError(error, stack, 'AuthProvider.loginWithPassword');
      _errorMessage = 'Unable to log in. Please try again.';
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// True when this app runs inside another web app that owns sign-in;
  /// logout buttons are then hidden.
  bool isEmbedded = false;

  /// Mirrors the session of the host web app this app is mounted in: signs
  /// in as [hostUser], or signs out locally when the host has none. Never
  /// calls Node `logout`, which would end the host's session too.
  Future<void> adoptHostSession(UserInfo? hostUser) async {
    // A branch switch in the host may keep the token.
    if (hostUser?.token == user?.token &&
        hostUser?.branchId == user?.branchId) {
      return;
    }
    await _authService.clearLocalSession();
    // The previous session's branch, role actions and settings must not leak into the new one.
    _clearBranchState();
    if (hostUser == null) {
      _handleSessionExpired();
      return;
    }
    user = await _authService.startSession(hostUser);
    _username = hostUser.userName;
    _step = AuthStep.authenticated;
    notifyListeners();
  }

  /// Users of the current branch holding [roleId] (see [RoleIds]).
  Future<List<RoleUser>> usersByRole(int roleId) =>
      _authService.getUsersByRole(roleId);

  /// Every active role of the organization (Node `listOrgRoles`).
  Future<List<OrgRole>> orgRoles() => _authService.listOrgRoles();

  /// Employees of the current branch assigned [roleId] (Node `listOrgEmployees`).
  Future<List<RoleUser>> orgEmployees(int roleId) =>
      _authService.listOrgEmployees(roleId);

  /// Name of the school being worked in: the selected branch's, else the signed-in user's.
  String? get schoolName => [
    selectedBranch?.schoolName,
    user?.schoolName,
  ].firstWhere((name) => name != null && name.isNotEmpty, orElse: () => null);

  Future<BranchLogo?>? _branchLogo;

  /// The current branch's logo, fetched once per branch; null when it cannot be
  /// loaded, and then asked for again next time.
  Future<BranchLogo?> branchLogo() => _branchLogo ??= _loadBranchLogo();

  Future<BranchLogo?> _loadBranchLogo() async {
    try {
      return await _authService.getBranchLogo();
    } catch (error, stack) {
      reportError(error, stack, 'AuthProvider.branchLogo');
      _branchLogo = null;
      return null;
    }
  }

  /// Node role ids of the signed-in user.
  List<int> get roleIds => [
    for (final role in user?.roles ?? const <Role>[]) role.id,
  ];

  /// Fetches actions permitted for the current user role against `/v1.0/getActionsByRole`.
  Future<void> getRoleActions({bool isSplash = false}) async {
    if (user == null) {
      await logout();
      return;
    }

    loading = true;
    notifyListeners();

    try {
      roleActions = await _authService.getRoleActions();
    } catch (e, stack) {
      reportError(e, stack, 'AuthProvider.getRoleActions');
      // Keep cached role actions if available
      roleActions = _userLocalStorage.getRoleActions();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Branch-level admin settings; null until loaded (or when the call fails).
  AppSettings? appSettings;

  /// Fetches the admin app settings for the current branch.
  Future<void> getAdminAppSettings() async {
    try {
      appSettings = await _authService.getAdminAppSettings();
      notifyListeners();
    } catch (error, stack) {
      reportError(error, stack, 'AuthProvider.getAdminAppSettings');
      // Keep the previous settings; callers fall back to permissive defaults.
    }
  }

  /// Fetches branches for zonal admin against `/v1.0/getBranchesByZoneId`.
  Future<void> getBranchesByZoneId() async {
    loading = true;
    notifyListeners();

    try {
      branches = await _authService.getBranchesByZoneId();
    } catch (error, stack) {
      reportError(error, stack, 'AuthProvider.getBranchesByZoneId');
      branches = <Branch>[];
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Sets the active branch for a zonal admin/supervisor session.
  Future<void> selectZonalBranch(Branch branch) async {
    selectedBranch = branch;
    _branchLogo = null;
    await _userLocalStorage.saveSelectedBranch(branch);
    await getRoleActions();
    notifyListeners();
  }

  /// Clears the currently selected zonal branch to allow picking another branch.
  Future<void> clearSelectedBranch() async {
    selectedBranch = null;
    appSettings = null;
    _branchLogo = null;
    await _userLocalStorage.clearSelectedBranch();
    notifyListeners();
  }

  /// Fetches person types against `/v1.0/getPersonTypes`.
  Future<void> getPersonTypes() async {
    loading = true;
    notifyListeners();

    try {
      personTypes = await _authService.getPersonTypes();
    } catch (error, stack) {
      reportError(error, stack, 'AuthProvider.getPersonTypes');
      personTypes = _userLocalStorage.getPersonTypes();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Fetches assigned class and section entities against `/v1.0/getAssignedEntities`.
  Future<void> getAssignedEntities({bool forAttendance = false}) async {
    loading = true;
    notifyListeners();

    try {
      assignedEntityClasses = await _authService.getAssignedEntities(
        forAttendance: forAttendance,
      );
    } catch (error, stack) {
      reportError(error, stack, 'AuthProvider.getAssignedEntities');
      assignedEntityClasses = <AssignedEntityClass>[];
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Navigates back from OTP verification to the username entry step.
  void backToRequestOtp() {
    _step = AuthStep.requestOtp;
    _errorMessage = null;
    _receivedPin = null;
    otpSent = false;
    notifyListeners();
  }

  /// Registers the device push token for the signed-in user.
  Future<void> registerPushToken(String token) =>
      _authService.registerPushToken(token);

  /// Logs out the user and resets all local state and Hive boxes.
  Future<void> logout() async {
    loading = true;
    notifyListeners();

    try {
      await _authService.logout();
    } finally {
      _clearSessionState();
      _errorMessage = null;
      loading = false;
      notifyListeners();
    }
  }

  /// Forgets the signed-in user and everything loaded for their branch.
  void _clearSessionState() {
    user = null;
    _username = '';
    _receivedPin = null;
    otpSent = false;
    _clearBranchState();
    _step = AuthStep.requestOtp;
  }

  /// Forgets what was loaded for the current branch (it may be another branch next).
  void _clearBranchState() {
    selectedBranch = null;
    appSettings = null;
    _branchLogo = null;
    roleActions = <RoleActions>[];
    branches = <Branch>[];
    personTypes = <PersonType>[];
    assignedEntityClasses = <AssignedEntityClass>[];
  }

  void _handleSessionExpired() {
    _clearSessionState();
    _errorMessage = 'Session expired. Please log in again.';
    notifyListeners();
  }

  bool _isGenericUnauthorized(String message) {
    final normalized = message.trim().toLowerCase().replaceAll(
      RegExp(r'[\s\-_\.]'),
      '',
    );
    return normalized == 'unauthorized' ||
        normalized == 'unauthorizedaccess' ||
        normalized == 'invalidcredentials';
  }
}
