import 'package:attendance/attendance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sends only the fields of the chosen period', () {
    expect(const AttendanceReportPeriod.month('03', '2026').toJson(), {
      'ReportMode': 'bymonth',
      'Month': '03',
      'Year': '2026',
    });
    expect(AttendanceReportPeriod.day(DateTime(2026, 3, 5)).toJson(), {
      'ReportMode': 'bydate',
      'FromDate': '03/05/2026',
    });
  });

  test('keeps loaded pages per filter and appends the next one', () async {
    final report = AttendanceReport<String>(
      (key, page) async => AttendancePage(items: ['$key$page'], total: 2),
    );
    await report.load('P');
    expect(report.page('P')!.hasMore, isTrue);
    await report.loadMore('P');
    expect(report.page('P')!.items, ['P1', 'P2']);
    expect(report.page('P')!.hasMore, isFalse);
    expect(report.page(), isNull);
  });

  test('reads rows and the total', () {
    final page = AttendancePage.fromJson({
      'metadata': {'total': 12},
      'data': [
        {'Standard': '5', 'Section': 'A', 'AttdPercent': 80},
      ],
    }, ClassAttendanceStat.fromJson);
    expect(page.total, 12);
    expect(page.items.single.percent, 80);
  });
}
