import 'package:attendance/attendance.dart';
import 'package:material_ui/material_ui.dart';

/// The loaded rows of an [AttendanceReport] with pull-to-refresh and "load more".
class AttendanceReportList<T> extends StatelessWidget {
  const AttendanceReportList({
    required this.report,
    required this.itemBuilder,
    required this.emptyMessage,
    this.filterKey = '',
    super.key,
  });

  final AttendanceReport<T> report;
  final Widget Function(T item) itemBuilder;
  final String emptyMessage;
  final String filterKey;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: report,
      builder: (context, _) {
        final page = report.page(filterKey);
        if (page == null && report.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = page?.items ?? <T>[];
        return RefreshIndicator(
          onRefresh: () => report.load(filterKey),
          child: ListView(
            padding: const EdgeInsets.all(16),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: itemBuilder(item),
                ),
              if (report.errorMessage case final message?)
                Center(child: Text(message))
              else if (items.isEmpty)
                Center(child: Text(emptyMessage)),
              if (report.isLoading)
                const Center(child: CircularProgressIndicator())
              else if (page != null && page.hasMore)
                TextButton(
                  onPressed: () => report.loadMore(filterKey),
                  child: Text('Load more (${items.length} of ${page.total})'),
                ),
            ],
          ),
        );
      },
    );
  }
}
