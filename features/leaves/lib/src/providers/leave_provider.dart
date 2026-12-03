import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:leaves/src/models/leave_application.dart';
import 'package:leaves/src/models/leave_balance.dart';
import 'package:leaves/src/models/leave_request.dart';
import 'package:leaves/src/services/leave_service.dart';

@lazySingleton
class LeaveProvider extends ChangeNotifier {
  LeaveProvider(this._service, this._userStorage);

  final LeaveService _service;
  final UserLocalStorage _userStorage;

  bool _loading = false;
  bool _submitting = false;
  String? _errorMessage;
  List<LeaveBalance> _leaveBalances = [];
  int _selectedYear = DateTime.now().year;
  bool _onlyAccessibleLeaves = false;

  String _selectedAppliedStatus = 'Requested';
  final Map<String, List<LeaveApplication>> _appliedLeaves = {
    'Requested': [],
    'Approved': [],
    'Rejected': [],
  };
  final Map<String, bool> _loadingAppliedByStatus = {
    'Requested': false,
    'Approved': false,
    'Rejected': false,
  };
  final Map<String, bool> _hasLoadedAppliedByStatus = {
    'Requested': false,
    'Approved': false,
    'Rejected': false,
  };
  final Map<String, String?> _appliedErrorsByStatus = {
    'Requested': null,
    'Approved': null,
    'Rejected': null,
  };

  String _normalizeStatus(String status) {
    if (status.isEmpty) return 'Requested';
    final lower = status.toLowerCase();
    if (lower == 'approved') return 'Approved';
    if (lower == 'rejected') return 'Rejected';
    return 'Requested';
  }

  bool get loading => _loading;
  bool get submitting => _submitting;
  bool get loadingApplied => isAppliedLeavesLoading(_selectedAppliedStatus);
  String? get errorMessage =>
      _appliedErrorsByStatus[_selectedAppliedStatus] ?? _errorMessage;
  List<LeaveBalance> get leaveBalances => _leaveBalances;
  int get selectedYear => _selectedYear;
  bool get onlyAccessibleLeaves => _onlyAccessibleLeaves;
  String get selectedAppliedStatus => _selectedAppliedStatus;

  List<LeaveApplication> get currentAppliedLeaves =>
      getAppliedLeaves(_selectedAppliedStatus);

  List<LeaveApplication> getAppliedLeaves(String status) {
    final key = _normalizeStatus(status);
    return _appliedLeaves[key] ?? [];
  }

  bool isAppliedLeavesLoading(String status) {
    final key = _normalizeStatus(status);
    return _loadingAppliedByStatus[key] ?? false;
  }

  bool hasLoadedAppliedLeaves(String status) {
    final key = _normalizeStatus(status);
    return _hasLoadedAppliedByStatus[key] ?? false;
  }

  String? getAppliedLeavesError(String status) {
    final key = _normalizeStatus(status);
    return _appliedErrorsByStatus[key];
  }

  int appliedCount(String status) {
    final key = _normalizeStatus(status);
    return (_appliedLeaves[key] ?? []).length;
  }

  List<LeaveBalance> get displayedLeaves {
    if (_onlyAccessibleLeaves) {
      return _leaveBalances.where((l) => l.isEmpAccess).toList();
    }
    return _leaveBalances;
  }

  double get totalAllocated =>
      _leaveBalances.fold(0.0, (sum, item) => sum + item.allocatedDays);

  double get totalTaken =>
      _leaveBalances.fold(0.0, (sum, item) => sum + item.takenDays);

  double get totalBalance =>
      _leaveBalances.fold(0.0, (sum, item) => sum + item.remainingDays);

  /// Drops the signed-out user's data.
  void clear() {
    _leaveBalances = [];
    for (final status in _appliedLeaves.keys) {
      _appliedLeaves[status] = [];
      _hasLoadedAppliedByStatus[status] = false;
      _appliedErrorsByStatus[status] = null;
    }
    _errorMessage = null;
    notifyListeners();
  }

  void setFilterAccessibleOnly(bool value) {
    _onlyAccessibleLeaves = value;
    notifyListeners();
  }

  void setYear(int year, {int? employeeId}) {
    if (_selectedYear == year) return;
    _selectedYear = year;
    notifyListeners();
    fetchLeaveBalances(employeeId: employeeId, year: year);
  }

  Future<void> fetchLeaveBalances({int? employeeId, int? year}) async {
    final targetYear = year ?? _selectedYear;
    _selectedYear = targetYear;

    final resolvedEmpId = employeeId ?? _userStorage.getUser()?.id ?? 0;
    if (resolvedEmpId == 0) {
      _errorMessage = 'Employee profile not found. Please log in again.';
      notifyListeners();
      return;
    }

    _loading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _leaveBalances = await _service.getBalances(resolvedEmpId, targetYear);
    } catch (error, stack) {
      reportError(error, stack, 'LeaveProvider.fetchLeaveBalances');
      _errorMessage = 'Failed to fetch leave balances. Please try again.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> submitLeaveRequest(LeaveRequestPayload payload) async {
    _submitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.submit(payload);
      // Keep balances and the requested list up to date.
      await fetchLeaveBalances(employeeId: payload.employeeId);
      await fetchAppliedLeaves(
        employeeId: payload.employeeId,
        status: 'Requested',
        refresh: true,
      );
      return true;
    } catch (error, stack) {
      reportError(error, stack, 'LeaveProvider.submitLeaveRequest');
      _errorMessage = 'Failed to submit leave request. Please try again.';
      return false;
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }

  void setAppliedStatus(String status, {int? employeeId}) {
    final normalized = _normalizeStatus(status);
    final isDifferentStatus = _selectedAppliedStatus != normalized;
    if (isDifferentStatus) {
      _selectedAppliedStatus = normalized;
      notifyListeners();
    }
    if (!hasLoadedAppliedLeaves(normalized) &&
        !isAppliedLeavesLoading(normalized)) {
      fetchAppliedLeaves(employeeId: employeeId, status: normalized);
    }
  }

  Future<void> fetchAppliedLeaves({
    int? employeeId,
    String? status,
    bool refresh = false,
  }) async {
    final targetStatus = _normalizeStatus(status ?? _selectedAppliedStatus);
    _selectedAppliedStatus = targetStatus;

    if (!refresh &&
        hasLoadedAppliedLeaves(targetStatus) &&
        !isAppliedLeavesLoading(targetStatus)) {
      return;
    }

    final resolvedEmpId = employeeId ?? _userStorage.getUser()?.id ?? 0;
    if (resolvedEmpId == 0) {
      const errorMsg = 'Employee profile not found. Please log in again.';
      _appliedErrorsByStatus[targetStatus] = errorMsg;
      _errorMessage = errorMsg;
      notifyListeners();
      return;
    }

    _loadingAppliedByStatus[targetStatus] = true;
    _appliedErrorsByStatus[targetStatus] = null;
    _errorMessage = null;
    notifyListeners();

    try {
      _appliedLeaves[targetStatus] = await _service.getApplications(
        resolvedEmpId,
        targetStatus,
      );
      _hasLoadedAppliedByStatus[targetStatus] = true;
    } catch (error, stack) {
      reportError(error, stack, 'LeaveProvider.fetchAppliedLeaves');
      const errorMsg = 'Failed to fetch applied leaves. Please try again.';
      _appliedErrorsByStatus[targetStatus] = errorMsg;
      _errorMessage = errorMsg;
    } finally {
      _loadingAppliedByStatus[targetStatus] = false;
      notifyListeners();
    }
  }

  Future<void> fetchAllAppliedLeaves({
    int? employeeId,
    bool refresh = false,
  }) async {
    await Future.wait([
      fetchAppliedLeaves(
        employeeId: employeeId,
        status: 'Requested',
        refresh: refresh,
      ),
      fetchAppliedLeaves(
        employeeId: employeeId,
        status: 'Approved',
        refresh: refresh,
      ),
      fetchAppliedLeaves(
        employeeId: employeeId,
        status: 'Rejected',
        refresh: refresh,
      ),
    ]);
  }
}
