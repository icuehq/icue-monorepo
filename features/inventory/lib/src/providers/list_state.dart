import 'package:flutter/foundation.dart';
import 'package:icue_firebase/icue_firebase.dart';

typedef ListQuery = Query<Map<String, dynamic>>;

/// [base] narrowed to one [status] and, when [search] is set, to the rows whose
/// [searchField] starts with it (ordered by that field); otherwise newest first.
/// Case follows how the field is stored: [upperCase] for generated numbers like `PO/2025-26/1`.
ListQuery filteredQuery(
  ListQuery base, {
  String? status,
  String statusField = 'status',
  String search = '',
  String searchField = 'number',
  bool upperCase = true,
}) {
  var query = base;
  if (status != null) query = query.where(statusField, isEqualTo: status);
  if (search.isEmpty) return query.orderBy('createdAt', descending: true);
  final prefix = upperCase ? search.toUpperCase() : search;
  return query
      .where(searchField, isGreaterThanOrEqualTo: prefix)
      .where(searchField, isLessThan: '$prefix')
      .orderBy(searchField);
}

/// One paged list page: its status filter, search text and Firestore pager.
/// Every change reloads from the first page; [onChange] rebuilds listeners.
class ListState<T> {
  ListState({
    required this.query,
    required this.fromDocument,
    required this.onChange,
    this.afterPage,
    this.localSearch,
  }) {
    pager.addListener(_pagerChanged);
  }

  /// Set: [search] filters the loaded rows in memory instead of querying Firestore.
  final bool Function(T row, String search)? localSearch;

  final Future<ListQuery> Function(String? status, String search) query;
  final T Function(DocumentSnapshot<Map<String, dynamic>> document)
  fromDocument;
  final VoidCallback onChange;

  /// Runs when rows arrive (first page and "Load more"), e.g. to fetch item names.
  final Future<void> Function(List<T> items)? afterPage;

  final pager = FirestorePager<T>()..loading = true;
  String? status;
  String search = '';
  int _seen = 0;

  /// Bumped by every load and [reset]; building the query can be slow, and only the newest one counts.
  int _loads = 0;

  bool get filtered => status != null || search.isNotEmpty;

  /// The loaded rows, narrowed by [localSearch] when it is set.
  List<T> get rows {
    final matches = localSearch;
    final text = search.toLowerCase();
    return matches == null || text.isEmpty
        ? pager.items
        : [
            for (final row in pager.items)
              if (matches(row, text)) row,
          ];
  }

  /// The row count to show: the query's total, or the matches of a local search.
  int get count => localSearch != null && search.isNotEmpty
      ? rows.length
      : pager.total ?? pager.items.length;

  void _pagerChanged() {
    onChange();
    if (pager.loading || pager.items.length == _seen) return;
    _seen = pager.items.length;
    afterPage
        ?.call(pager.items)
        .then(
          (_) => onChange(),
          onError: (Object error, StackTrace stack) =>
              logError(error, stack, 'Loading the names of a list'),
        );
  }

  Future<void> load() async {
    _seen = 0;
    final load = ++_loads;
    final ListQuery current;
    try {
      current = await query(status, localSearch == null ? search : '');
    } catch (error, stack) {
      logError(error, stack, 'Preparing a list');
      if (load == _loads) pager.fail(error, retry: this.load);
      return;
    }
    if (load == _loads) await pager.loadQuery(current, fromDocument);
  }

  Future<void> setStatus(String? value) {
    status = value;
    return load();
  }

  Future<void> setSearch(String value) async {
    search = value.trim();
    if (localSearch == null) return load();
    onChange();
  }

  /// Forgets the filters and rows (sign-out or branch change) without loading again.
  void reset() {
    _loads++;
    status = null;
    search = '';
    _seen = 0;
    pager
      ..clear()
      ..loading = true;
  }

  Future<void> clear() {
    status = null;
    search = '';
    return load();
  }
}
