import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_problem_row.dart';

/// One kind of problem: what is wrong in plain words, a fix for every row at once when there is
/// one, and the rows (a few, then all on request), each fixable on its own.
class BookImportProblemSection extends StatefulWidget {
  const BookImportProblemSection({
    required this.number,
    required this.group,
    required this.onFix,
    super.key,
  });

  final int number;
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

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: scheme.error),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: scheme.errorContainer,
                          child: Icon(
                            _icons[group.column] ?? Icons.error_outline,
                            size: 18,
                            color: scheme.error,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${widget.number}. ${group.problem}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.errorContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '$count ${count == 1 ? 'row' : 'rows'}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onErrorContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'How to fix: ${group.fix}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (count > 1 &&
                        (group.canClear || group.hasSuggestions)) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Fix all $count at once:',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (group.hasSuggestions)
                            IcueButton(
                              label: 'Use the suggested value',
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
                    ],
                    const SizedBox(height: 12),
                    for (final (index, row) in rows.indexed) ...[
                      if (index > 0) const Divider(height: 1),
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
                    if (count > _shown)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () =>
                              setState(() => _expanded = !_expanded),
                          icon: Icon(
                            _expanded
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                          ),
                          label: Text(
                            _expanded ? 'Show fewer' : 'Show all $count rows',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
