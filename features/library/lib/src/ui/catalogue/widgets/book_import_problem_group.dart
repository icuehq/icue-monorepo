import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_category_conflict.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_problem_row.dart';

/// One kind of problem: what is wrong in plain words, a fix for every row at once when there is
/// one, and the rows (a few, then all on request), each fixable on its own.
class BookImportProblemSection extends StatefulWidget {
  const BookImportProblemSection({
    required this.group,
    required this.onFix,
    super.key,
  });

  final BookImportProblemGroup group;
  final void Function(List<(int, String, String)> cells) onFix;

  @override
  State<BookImportProblemSection> createState() =>
      _BookImportProblemSectionState();
}

class _BookImportProblemSectionState extends State<BookImportProblemSection> {
  static const _shown = 5;
  bool _expanded = false;

  static const _icons = {
    'title': Icons.title_rounded,
    'authors': Icons.person_outline_rounded,
    'category': Icons.category_outlined,
    'barcode': Icons.qr_code_2_rounded,
    'price': Icons.currency_rupee_rounded,
    'acquiredDate': Icons.event_outlined,
    'year': Icons.calendar_today_outlined,
    'pages': Icons.menu_book_outlined,
  };

  /// Applies [valueOf] to every row of the problem once the user confirms.
  Future<void> _fixAll(
    String Function(BookImportProblemRow row) valueOf, {
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final group = widget.group;
    final confirmed = await IcueDialog.confirm(
      context,
      title: title,
      message:
          '$message\n\nOnly this import uses the new values; your spreadsheet file is not changed. '
          'You can put the old values back with "Undo my changes".',
      confirmLabel: confirmLabel,
    );
    if (!confirmed || !mounted) return;
    widget.onFix([
      for (final row in group.rows) (row.line, group.column, valueOf(row)),
    ]);
  }

  /// "row 119 becomes "Fiction"" for the first row, as an example in the confirmation.
  String _example(BookImportProblemRow row, String value) =>
      'For example, row ${row.line} (${row.title.isEmpty ? 'no title' : row.title}) '
      'changes from "${row.value ?? ''}" to ${value.isEmpty ? 'empty' : '"$value"'}.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final group = widget.group;
    final count = group.rows.length;
    final column = bookImportHeader(group.column);
    final rows = _expanded ? group.rows : group.rows.take(_shown).toList();
    // Copies that disagree with their book's first copy are fixed once per book.
    final books = group.byFirstCopy.entries.toList();
    final items = books.isEmpty ? count : books.length;
    final hidden = items - _shown;
    final canFixAll = count > 1 && (group.canClear || group.hasSuggestions);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: scheme.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _icons[group.column] ?? Icons.error_outline,
                    size: 20,
                    color: scheme.error,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            group.problem,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IcueStatusPill(
                            label: books.isEmpty
                                ? '$count ${count == 1 ? 'row' : 'rows'}'
                                : '${books.length} ${books.length == 1 ? 'book' : 'books'}',
                            color: scheme.error,
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        group.fix,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (canFixAll)
            Container(
              color: scheme.surfaceContainerLow,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(Icons.bolt_rounded, size: 18, color: scheme.primary),
                  Text(
                    'Fix all $count at once',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  if (group.hasSuggestions)
                    IcueButton(
                      label: books.isEmpty
                          ? 'Use the suggested values'
                          : "Use each first copy's category",
                      leadingIcon: Icons.auto_fix_high_rounded,
                      size: IcueButtonSize.small,
                      onPressed: () => _fixAll(
                        (row) => row.suggestion!,
                        title: 'Use the suggested values?',
                        message:
                            '$column will change on all $count rows to the value suggested for each. '
                            '${_example(group.rows.first, group.rows.first.suggestion!)}',
                        confirmLabel: 'Change $count rows',
                      ),
                    ),
                  if (group.canClear)
                    IcueButton(
                      label: 'Leave $column empty',
                      leadingIcon: Icons.backspace_outlined,
                      variant: IcueButtonVariant.outline,
                      size: IcueButtonSize.small,
                      onPressed: () => _fixAll(
                        (_) => '',
                        title: 'Leave $column empty?',
                        message:
                            '$column will be emptied on all $count rows. '
                            '${_example(group.rows.first, '')}',
                        confirmLabel: 'Empty $count rows',
                      ),
                    ),
                ],
              ),
            ),
          if (books.isNotEmpty)
            for (final MapEntry(key: firstCopyLine, value: copies)
                in _expanded ? books : books.take(_shown)) ...[
              Divider(height: 1, color: scheme.outlineVariant),
              BookImportCategoryConflictTile(
                key: ValueKey(firstCopyLine),
                firstCopyLine: firstCopyLine,
                rows: copies,
                options: group.options,
                onFix: widget.onFix,
              ),
            ]
          else
            for (final row in rows) ...[
              Divider(height: 1, color: scheme.outlineVariant),
              BookImportProblemRowTile(
                key: ValueKey('${row.line}|${row.value}'),
                row: row,
                column: group.column,
                options: group.options,
                canClear: group.canClear,
                onFix: (value) =>
                    widget.onFix([(row.line, group.column, value)]),
              ),
            ],
          if (hidden > 0) ...[
            Divider(height: 1, color: scheme.outlineVariant),
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: const RoundedRectangleBorder(),
              ),
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(
                _expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
              ),
              label: Text(
                _expanded
                    ? 'Show fewer'
                    : 'Show $hidden more ${books.isEmpty ? (hidden == 1 ? 'row' : 'rows') : (hidden == 1 ? 'book' : 'books')}',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
