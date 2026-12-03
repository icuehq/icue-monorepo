import 'package:exams/src/ui/exam_mgmt_page.dart';
import 'package:exams/src/ui/exam_results_page.dart';
import 'package:exams/src/ui/marks_correction_requests_page.dart';
import 'package:exams/src/ui/marks_entry_page.dart';
import 'package:go_router/go_router.dart';

abstract final class ExamRoutes {
  static const String exams = '/exams';
  static const String marksEntry = '/exams/marks-entry';
  static const String results = '/exams/results';
  static const String marksCorrections = '/exams/marks-corrections';
}

List<RouteBase> examRoutes() => [
  GoRoute(
    name: 'exams',
    path: ExamRoutes.exams,
    builder: (_, _) => const ExamMgmtPage(),
  ),
  GoRoute(
    name: 'exams.marks-entry',
    path: ExamRoutes.marksEntry,
    builder: (_, _) => const MarksEntryPage(),
  ),
  GoRoute(
    name: 'exams.results',
    path: ExamRoutes.results,
    builder: (_, _) => const ExamResultsPage(),
  ),
  GoRoute(
    name: 'exams.marks-corrections',
    path: ExamRoutes.marksCorrections,
    builder: (_, _) => const MarksCorrectionRequestsPage(),
  ),
];
