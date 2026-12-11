import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/import/book_import_duplicates.dart';

/// Books in the sheet that look like one book typed differently. For each group the user picks
/// the right spelling and merges the others into it, or says they are different books.
class BookImportDuplicatesCard extends StatelessWidget {
  const BookImportDuplicatesCard({
    required this.duplicates,
    required this.onMerge,
    required this.onKeepApart,
    super.key,
  });

  final List<BookImportDuplicate> duplicates;

  /// Cells that turn the other books' copies into copies of the kept book.
  final void Function(List<(int, String, String)> cells) onMerge;

  /// [BookImportDuplicate.key]s the user says are different books.
  final void Function(List<String> keys) onKeepApart;

  Future<void> _mergeAll(BuildContext context) async {
    final confirmed = await IcueDialog.confirm(
      context,
      title: 'Merge all ${duplicates.length} groups?',
      message:
          'In each group, the spelling with the most copies is kept and the other rows are '
          'changed to it, so their copies are added to that one book.\n\n'
          'Only this import uses the new values; your spreadsheet file is not changed. '
          'You can put the old values back with "Undo my changes".',
      confirmLabel: 'Merge ${duplicates.length} groups',
    );
    if (!confirmed) return;
    onMerge([
      for (final duplicate in duplicates)
        ...mergeCells(duplicate, duplicate.books.first),
    ]);
  }

  Future<void> _keepAllApart(BuildContext context) async {
    final confirmed = await IcueDialog.confirm(
      context,
      title: 'Keep all as different books?',
      message:
          'Every book in these ${duplicates.length} groups is imported as its own book, '
          'spelled as in your sheet.',
      confirmLabel: 'Keep all apart',
    );
    if (confirmed) onKeepApart([for (final item in duplicates) item.key]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = Colors.orange.shade800;
    final count = duplicates.length;

    return Container(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.content_copy_rounded, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  count == 1
                      ? '1 book may be typed in two ways'
                      : '$count books may be typed in more than one way',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'These titles are almost the same, probably a spelling slip, missing letter or '
            'apostrophe. Imported as they are, each spelling becomes a separate book. '
            'Pick the right spelling to merge them into one book, or keep them apart if they '
            'really are different books.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (count > 1) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                IcueButton(
                  label: 'Merge all, keeping the most used spelling',
                  leadingIcon: Icons.merge_rounded,
                  size: IcueButtonSize.small,
                  onPressed: () => _mergeAll(context),
                ),
                IcueButton(
                  label: 'Keep all apart',
                  variant: IcueButtonVariant.outline,
                  size: IcueButtonSize.small,
                  onPressed: () => _keepAllApart(context),
                ),
              ],
            ),
          ],
          for (final duplicate in duplicates) ...[
            const SizedBox(height: 12),
            _DuplicateGroup(
              key: ValueKey(duplicate.key),
              duplicate: duplicate,
              onMerge: onMerge,
              onKeepApart: () => onKeepApart([duplicate.key]),
            ),
          ],
        ],
      ),
    );
  }
}

/// One group of look-alike books, with the spelling to keep chosen by tapping it.
class _DuplicateGroup extends StatefulWidget {
  const _DuplicateGroup({
    required this.duplicate,
    required this.onMerge,
    required this.onKeepApart,
    super.key,
  });

  final BookImportDuplicate duplicate;
  final void Function(List<(int, String, String)> cells) onMerge;
  final VoidCallback onKeepApart;

  @override
  State<_DuplicateGroup> createState() => _DuplicateGroupState();
}

class _DuplicateGroupState extends State<_DuplicateGroup> {
  /// The book whose spelling is kept; the one with most copies at first.
  var _keep = 0;

  static String _rows(BookImportBook book) {
    final lines = [for (final copy in book.copies) copy.line];
    final shown = lines.take(6).join(', ');
    return '${lines.length == 1 ? 'row' : 'rows'} $shown'
        '${lines.length > 6 ? ' and ${lines.length - 6} more' : ''}';
  }

  Future<void> _merge() async {
    final books = widget.duplicate.books;
    final keep = books[_keep];
    final others = [
      for (final book in books)
        if (!identical(book, keep)) '"${book.title}"',
    ];
    final confirmed = await IcueDialog.confirm(
      context,
      title: 'Merge into one book?',
      message:
          '${others.join(', ')} will be changed to "${keep.title}" '
          '(with its author, publisher, edition and year), so all '
          '${widget.duplicate.copyCount} copies are added to that one book.\n\n'
          'Only this import uses the new values; your spreadsheet file is not changed.',
      confirmLabel: 'Merge into "${keep.title}"',
    );
    if (confirmed && mounted) {
      widget.onMerge(mergeCells(widget.duplicate, keep));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final books = widget.duplicate.books;
    final kept = books[_keep].book;

    /// A detail line, marked when it differs from the kept spelling's.
    Widget detail(String label, Object? value, Object? keptValue) {
      final text = '${value ?? ''}'.isEmpty ? '—' : '$value';
      final differs = '${value ?? ''}' != '${keptValue ?? ''}';
      return Text(
        '$label: $text',
        style: theme.textTheme.bodySmall?.copyWith(
          color: differs ? Colors.orange.shade900 : scheme.onSurfaceVariant,
          fontWeight: differs ? FontWeight.w700 : null,
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Tap the right spelling:',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          for (final (index, book) in books.indexed)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _keep = index),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 3),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: index == _keep
                      ? scheme.primaryContainer.withValues(alpha: 0.5)
                      : null,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: index == _keep
                        ? scheme.primary
                        : scheme.outlineVariant,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      index == _keep
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: index == _keep ? scheme.primary : scheme.outline,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            book.title,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 12,
                            runSpacing: 2,
                            children: [
                              detail(
                                'Author',
                                (book.book['authors']! as List).first,
                                (kept['authors']! as List).first,
                              ),
                              detail(
                                'Publisher',
                                book.book['publisher'],
                                kept['publisher'],
                              ),
                              if (book.book['edition'] != null ||
                                  kept['edition'] != null)
                                detail(
                                  'Edition',
                                  book.book['edition'],
                                  kept['edition'],
                                ),
                              if (book.book['year'] != null ||
                                  kept['year'] != null)
                                detail('Year', book.book['year'], kept['year']),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${book.copies.length} ${book.copies.length == 1 ? 'copy' : 'copies'} · ${_rows(book)}',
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
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              IcueButton(
                label: 'Merge into the selected spelling',
                leadingIcon: Icons.merge_rounded,
                size: IcueButtonSize.small,
                onPressed: _merge,
              ),
              IcueButton(
                label: 'These are different books',
                variant: IcueButtonVariant.outline,
                size: IcueButtonSize.small,
                onPressed: widget.onKeepApart,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
