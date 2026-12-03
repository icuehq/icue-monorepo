import 'package:api_client/api_client.dart';
import 'package:attendance/src/models/class_attendance.dart';
import 'package:attendance/src/services/attendance_service.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

/// Pages of one class attendance report, kept per filter key so that tabs
/// switch without reloading.
class AttendanceReport<T> extends ChangeNotifier {
  AttendanceReport(this._fetch);

  final Future<AttendancePage<T>> Function(String key, int page) _fetch;
  final Map<String, AttendancePage<T>> _pages = {};
  final Map<String, int> _lastPage = {};

  bool isLoading = false;
  String? errorMessage;
  var _generation = 0;

  AttendancePage<T>? page([String key = '']) => _pages[key];

  Future<void> load([String key = '']) => _load(key, 1);

  Future<void> loadMore([String key = '']) =>
      _load(key, (_lastPage[key] ?? 0) + 1);

  /// Forgets every page, after a filter change.
  void clear() {
    _generation++;
    _pages.clear();
    _lastPage.clear();
    isLoading = false;
    errorMessage = null;
  }

  Future<void> _load(String key, int number) async {
    final generation = _generation;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final next = await _fetch(key, number);
      if (generation != _generation) return;
      final current = _pages[key];
      _pages[key] = number == 1 || current == null
          ? next
          : current.followedBy(next);
      _lastPage[key] = number;
    } catch (error, stack) {
      reportError(error, stack, 'AttendanceReport.load');
      if (generation == _generation) {
        errorMessage = 'Could not load attendance. Pull down to try again.';
      }
    }
    if (generation == _generation) {
      isLoading = false;
      notifyListeners();
    }
  }
}

/// Creates the reports behind the class attendance statistics screens.
@injectable
class ClassAttendanceProvider {
  const ClassAttendanceProvider(this._service);

  final AttendanceService _service;

  AttendanceReport<ClassAttendanceStat> stats(
    ({AttendanceReportPeriod period, int? classId, String? section}) Function()
    filter,
  ) => AttendanceReport((_, page) {
    final current = filter();
    return _service.getClassAttendanceStats(
      period: current.period,
      classId: current.classId,
      section: current.section,
      page: page,
    );
  });

  /// Keyed by status: `''` for all, `P` or `A`.
  AttendanceReport<ClassAttendanceRecord> records({
    required AttendanceReportPeriod period,
    required int classId,
    required String section,
  }) => AttendanceReport(
    (status, page) => _service.getClassAttendance(
      period: period,
      classId: classId,
      section: section,
      status: status,
      page: page,
    ),
  );
}
