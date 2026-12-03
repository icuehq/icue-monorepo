import 'package:icue_ui/icue_ui.dart';
import 'package:inventory/src/providers/list_state.dart';
import 'package:material_ui/material_ui.dart';

/// Wide-screen [IcueTable] over a [ListState]: the status filter is a Firestore query (the state
/// reloads), search too unless the state searches locally; rows come from the state.
class PagedListTable<T> extends StatelessWidget {
  const PagedListTable({
    required this.title,
    required this.state,
    required this.statuses,
    required this.columns,
    required this.rowKey,
    required this.rowLabel,
    required this.onOpen,
    required this.emptyMessage,
    this.searchHint,
    this.primaryAction,
    this.secondaryAction,
    this.rowActions,
    this.extraFilters = const [],
    this.extraFiltered = false,
    this.onClearFilters,
    super.key,
  });

  final String title;
  final ListState<T> state;
  final Map<String, String> statuses;
  final List<IcueTableColumn<T>> columns;
  final String Function(T row) rowKey;
  final String Function(T row) rowLabel;
  final void Function(T row) onOpen;
  final String emptyMessage;

  /// Null hides the search box (the list has nothing searchable by prefix).
  final String? searchHint;
  final IcueTableAction? primaryAction;
  final IcueTableAction? secondaryAction;
  final List<IcueTableRowAction<T>> Function(T row)? rowActions;

  /// Filters beyond status (e.g. Store); [extraFiltered] says one is set and
  /// [onClearFilters] (default: the state's) resets everything.
  final List<IcueTableFilter> extraFilters;
  final bool extraFiltered;
  final Future<void> Function()? onClearFilters;

  @override
  Widget build(BuildContext context) {
    final pager = state.pager;
    return IcueTable<T>(
      title: title,
      rows: state.rows,
      rowKey: rowKey,
      rowLabel: rowLabel,
      count: state.count,
      status: IcueTableStatus.pager(pager),
      onRetry: pager.retry,
      pagination: IcueTablePagination.pager(pager),
      onRowTap: onOpen,
      searchHint: searchHint ?? 'Search',
      initialSearch: state.search,
      searchDebounce: const Duration(milliseconds: 400),
      onSearchChanged: searchHint == null ? null : state.setSearch,
      filters: [
        if (statuses.isNotEmpty)
          IcueTableFilter(
            id: 'status',
            label: 'Status',
            options: [
              for (final MapEntry(:key, :value) in statuses.entries)
                IcueTableFilterOption(key, value),
            ],
            value: state.status,
            onChanged: state.setStatus,
          ),
        ...extraFilters,
      ],
      isFiltered: state.filtered || extraFiltered,
      onClearFilters: onClearFilters ?? state.clear,
      primaryAction: primaryAction,
      secondaryAction: secondaryAction,
      rowActions: rowActions,
      emptyTitle: 'No ${title.toLowerCase()}',
      emptyMessage: emptyMessage,
      columns: columns,
    );
  }
}
