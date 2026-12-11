import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/import/book_import_duplicates.dart';

/// What the import does with one row of a look-alike group.
enum BookImportDuplicateRole { keep, merge, separate }

/// One group of look-alike books. Each row is the spelling to keep, merged into it, or a
/// separate book; the footer says what will be imported and applies it.
class BookImportDuplicateGroup extends StatefulWidget {
  const BookImportDuplicateGroup({
    required this.number,
    required this.total,
    required this.duplicate,
    required this.onMerge,
    required this.onKeepApart,
    super.key,
  });

  final int number;
  final int total;
  final BookImportDuplicate duplicate;
  final void Function(List<(int, String, String)> cells, List<String> keptApart)
  onMerge;
  final VoidCallback onKeepApart;

  @override
  State<BookImportDuplicateGroup> createState() =>
      _BookImportDuplicateGroupState();
}

class _BookImportDuplicateGroupState extends State<BookImportDuplicateGroup> {
  /// The book whose spelling is kept; the one with most copies at first.
  var _keep = 0;

  /// Books that are not the kept book; at first those with another edition or year.
  late final Set<int> _apart = {
    for (final (index, book) in _books.indexed)
      if (_text(book.book['edition']) != _text(_books.first.book['edition']) ||
          _text(book.book['year']) != _text(_books.first.book['year']))
        index,
  };

  List<BookImportBook> get _books => widget.duplicate.books;

  static String _text(Object? value) => '${value ?? ''}';

  BookImportDuplicateRole _roleOf(int index) => index == _keep
      ? BookImportDuplicateRole.keep
      : _apart.contains(index)
      ? BookImportDuplicateRole.separate
      : BookImportDuplicateRole.merge;

  void _setRole(int index, BookImportDuplicateRole role) => setState(() {
    switch (role) {
      case BookImportDuplicateRole.keep:
        // The spelling kept before becomes one merged into this one.
        _apart.remove(index);
        _keep = index;
      case BookImportDuplicateRole.merge:
        _apart.remove(index);
      case BookImportDuplicateRole.separate:
        _apart.add(index);
    }
  });

  void _apply() {
    final keep = _books[_keep];
    final merged = [
      for (final (index, book) in _books.indexed)
        if (_roleOf(index) == BookImportDuplicateRole.merge) book,
    ];
    if (merged.isEmpty) return widget.onKeepApart();
    final apart = [for (final index in _apart) _books[index]];
    // With one book left out it is settled; with more, the group comes back without the merged
    // rows, so the user can say whether those are one book.
    widget.onMerge(mergeCells([keep, ...merged], keep), [
      if (apart.length == 1) BookImportDuplicate([keep, apart.single]).key,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mergedCount = _books.length - 1 - _apart.length;
    final copies = [
      for (final (index, book) in _books.indexed)
        if (_roleOf(index) != BookImportDuplicateRole.separate)
          book.copies.length,
    ].fold(0, (sum, count) => sum + count);
    final separate = _apart.length;
    String books(int count) => count == 1 ? '1 book' : '$count books';
    String copiesOf(int count) => count == 1 ? '1 copy' : '$count copies';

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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Text(
                  widget.total == 1
                      ? 'Look-alike titles'
                      : 'Group ${widget.number} of ${widget.total}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 10),
                IcueStatusPill(
                  label:
                      '${_books.length} spellings · '
                      '${copiesOf(widget.duplicate.copyCount)}',
                  color: scheme.onSurfaceVariant,
                  compact: true,
                ),
              ],
            ),
          ),
          for (final (index, book) in _books.indexed) ...[
            Divider(height: 1, color: scheme.outlineVariant),
            _BookRow(
              book: book,
              kept: _books[_keep],
              role: _roleOf(index),
              onRole: (role) => _setRole(index, role),
            ),
          ],
          Container(
            color: scheme.surfaceContainerLow,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_outlined,
                      size: 18,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(text: 'Imports '),
                          TextSpan(
                            text: mergedCount == 0
                                ? books(_books.length)
                                : '1 book with ${copiesOf(copies)}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (mergedCount > 0 && separate > 0) ...[
                            const TextSpan(text: ' and '),
                            TextSpan(
                              text: separate == 1
                                  ? '1 separate book'
                                  : '$separate separate books',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
                IcueButton(
                  label: mergedCount == 0
                      ? 'Keep as ${books(_books.length)}'
                      : mergedCount == 1
                      ? 'Merge 1 row'
                      : 'Merge $mergedCount rows',
                  leadingIcon: mergedCount == 0
                      ? Icons.call_split_rounded
                      : Icons.merge_rounded,
                  size: IcueButtonSize.small,
                  onPressed: _apply,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One spelling: its details, with what differs from the kept spelling highlighted, and the
/// Keep / Merge / Separate switch.
class _BookRow extends StatelessWidget {
  const _BookRow({
    required this.book,
    required this.kept,
    required this.role,
    required this.onRole,
  });

  final BookImportBook book;
  final BookImportBook kept;
  final BookImportDuplicateRole role;
  final ValueChanged<BookImportDuplicateRole> onRole;

  static String _rows(BookImportBook book) {
    final lines = [for (final copy in book.copies) copy.line];
    final shown = lines.take(6).join(', ');
    return '${lines.length == 1 ? 'row' : 'rows'} $shown'
        '${lines.length > 6 ? ' and ${lines.length - 6} more' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isKept = role == BookImportDuplicateRole.keep;
    final isSeparate = role == BookImportDuplicateRole.separate;
    final accent = switch (role) {
      BookImportDuplicateRole.keep => scheme.primary,
      BookImportDuplicateRole.merge => scheme.primary.withValues(alpha: 0.35),
      BookImportDuplicateRole.separate => scheme.outline,
    };

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              book.title,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: isSeparate ? scheme.onSurfaceVariant : null,
              ),
            ),
            if (isKept)
              IcueStatusPill(
                label: 'Kept spelling',
                color: scheme.primary,
                icon: Icons.star_rounded,
                compact: true,
              )
            else if (isSeparate)
              IcueStatusPill(
                label: 'Separate book',
                color: scheme.onSurfaceVariant,
                icon: Icons.call_split_rounded,
                compact: true,
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final (icon, label, value, keptValue) in [
              (
                Icons.person_outline_rounded,
                'Author',
                (book.book['authors']! as List).first,
                (kept.book['authors']! as List).first,
              ),
              (
                Icons.apartment_rounded,
                'Publisher',
                book.book['publisher'],
                kept.book['publisher'],
              ),
              (
                Icons.layers_outlined,
                'Edition',
                book.book['edition'],
                kept.book['edition'],
              ),
              (
                Icons.event_outlined,
                'Year',
                book.book['year'],
                kept.book['year'],
              ),
            ])
              if ('${value ?? ''}'.isNotEmpty ||
                  '${keptValue ?? ''}'.isNotEmpty)
                _Detail(
                  icon: icon,
                  label: label,
                  value: '${value ?? ''}'.isEmpty ? 'none' : '$value',
                  differs: !isKept && '${value ?? ''}' != '${keptValue ?? ''}',
                ),
            _Detail(
              icon: Icons.inventory_2_outlined,
              label: 'Copies',
              value:
                  '${book.copies.length} '
                  '${book.copies.length == 1 ? 'copy' : 'copies'} · ${_rows(book)}',
              differs: false,
            ),
          ],
        ),
      ],
    );

    // Phones show the switch full width without icons, so its labels are not broken.
    final isWide = context.isWide;
    final picker = SegmentedButton<BookImportDuplicateRole>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        textStyle: theme.textTheme.labelMedium,
      ),
      segments: [
        ButtonSegment(
          value: BookImportDuplicateRole.keep,
          icon: isWide
              ? const Icon(Icons.star_outline_rounded, size: 16)
              : null,
          label: const Text('Keep'),
          tooltip: 'Use this spelling for the book',
        ),
        ButtonSegment(
          value: BookImportDuplicateRole.merge,
          icon: isWide ? const Icon(Icons.merge_rounded, size: 16) : null,
          label: const Text('Merge'),
          tooltip: 'Same book: add its copies to the kept spelling',
          enabled: !isKept,
        ),
        ButtonSegment(
          value: BookImportDuplicateRole.separate,
          icon: isWide ? const Icon(Icons.call_split_rounded, size: 16) : null,
          label: const Text('Separate'),
          tooltip: 'A different book: import it on its own',
          enabled: !isKept,
        ),
      ],
      selected: {role},
      onSelectionChanged: (selected) => onRole(selected.first),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: isKept ? scheme.primary.withValues(alpha: 0.06) : null,
        border: Border(left: BorderSide(color: accent, width: 4)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
      child: isWide
          ? Row(
              children: [
                Expanded(child: details),
                const SizedBox(width: 16),
                picker,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                details,
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: picker),
              ],
            ),
    );
  }
}

/// One detail of a spelling; highlighted when it differs from the kept spelling's.
class _Detail extends StatelessWidget {
  const _Detail({
    required this.icon,
    required this.label,
    required this.value,
    required this.differs,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool differs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = differs
        ? Colors.orange.shade900
        : theme.colorScheme.onSurfaceVariant;
    return Tooltip(
      message: differs ? '$label differs from the kept spelling' : label,
      child: Container(
        padding: differs
            ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
            : EdgeInsets.zero,
        decoration: differs
            ? BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              )
            : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              differs ? '$label $value' : value,
              style: theme.textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: differs ? FontWeight.w700 : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
