import 'package:facility_management/src/ui/basic_facility_task_detail_page.dart';
import 'package:facility_management/src/ui/facility_qr_scanner_page.dart';
import 'package:facility_management/src/ui/facility_qr_tasks_page.dart';
import 'package:facility_management/src/ui/facility_task_detail_page.dart';
import 'package:facility_management/src/ui/my_cleaning_tasks_page.dart';
import 'package:go_router/go_router.dart';

abstract final class FacilityRoutes {
  static const String myTasks = '/facility/tasks';
  static const String taskDetail = '/facility-task-detail';
  static const String qrTasks = '/facility-qr-tasks';
  static const String scanner = '/facility-qr-scanner';
  static const String basicScanner = '$scanner?mode=basic';
  static const String basicTaskDetail = '/basic-facility-task-detail';

  static String taskDetailFor(int taskId) => '$taskDetail?taskId=$taskId';
}

List<RouteBase> facilityRoutes() => [
  GoRoute(
    name: 'my-cleaning-tasks-page',
    path: FacilityRoutes.myTasks,
    builder: (_, _) => const MyCleaningTasksPage(),
  ),
  GoRoute(
    name: 'facility-task-detail-page',
    path: FacilityRoutes.taskDetail,
    redirect: (_, state) =>
        _taskId(state) == null ? FacilityRoutes.myTasks : null,
    builder: (_, state) => FacilityTaskDetailPage(taskId: _taskId(state)!),
  ),
  GoRoute(
    name: 'facility-qr-tasks-page',
    path: FacilityRoutes.qrTasks,
    builder: (_, state) => FacilityQrTasksPage(
      qrCode:
          state.uri.queryParameters['qrCode'] ?? _extra<String>(state) ?? '',
    ),
  ),
  GoRoute(
    name: 'facility-qr-scanner-page',
    path: FacilityRoutes.scanner,
    builder: (_, state) => FacilityQrScannerPage(
      isBasic: state.uri.queryParameters['mode'] == 'basic',
    ),
  ),
  GoRoute(
    name: 'basic-facility-task-detail-page',
    path: FacilityRoutes.basicTaskDetail,
    builder: (_, state) => BasicFacilityTaskDetailPage(
      qrCode: state.uri.queryParameters['qrCode'],
      taskId: _taskId(state),
    ),
  ),
];

int? _taskId(GoRouterState state) =>
    int.tryParse(state.uri.queryParameters['taskId'] ?? '') ??
    _extra<int>(state);

T? _extra<T>(GoRouterState state) => state.extra is T ? state.extra as T : null;
