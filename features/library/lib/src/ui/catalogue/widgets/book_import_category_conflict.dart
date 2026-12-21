import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_library/src/import/book_import.dart';

/// One book whose copies have different categories: what the sheet says for which rows, and
/// one category, the first copy's at first, to apply to every copy (the first one too).
class BookImportCategoryConflictTile extends StatefulWidget {
  const BookImportCategoryConflictTile({
    required this.firstCopyLine,
    required this.rows,
    required this.options,
    required this.onFix,
    super.key,
  });

  /// Row of the book's first copy, whose category is the suggestion of every other row.
  final int firstCopyLine;

  /// The copies whose category differs from the first copy's.
  final List<BookImportProblemRow> rows;

  /// Every category name of the library.
  final List<String>? options;
  final void Function(List<(int, String, String)> cells) onFix;

  @override
  State<BookImportCategoryConflictTile> createState() =>
      _BookImportCategoryConflictTileState();
}

class _BookImportCategoryConflictTileState
    extends State<BookImportCategoryConflictTile> {
  /// Category to the rows using it, the first copy's first.
  late final Map<String, List<int>> _used = () {
    final used = <String, List<int>>{
      widget.rows.first.suggestion ?? '': [widget.firstCopyLine],
    };
    for (final row in widget.rows) {
      used.putIfAbsent(row.value ?? '', () => []).add(row.line);
    }
    return used;
  }();

  late String _chosen = _used.keys.first;

  void _apply() => widget.onFix([
    (widget.firstCopyLine, 'category', _chosen),
    for (final row in widget.rows) (row.line, 'category', _chosen),
  ]);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final copies = widget.rows.length + 1;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    final facts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              widget.rows.first.title.isEmpty
                  ? '(no title)'
                  : widget.rows.first.title,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            IcueStatusPill(
              label: '$copies copies',
              color: scheme.onSurfaceVariant,
              compact: true,
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (final MapEntry(key: category, value: lines) in _used.entries)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text:
                        '${lines.length == 1 ? 'Row' : 'Rows'} '
                        '${lines.join(', ')}'
                        '${lines.first == widget.firstCopyLine ? ' (first copy)' : ''}'
                        ' ${lines.length == 1 ? 'says' : 'say'} ',
                  ),
                  TextSpan(
                    text: category.isEmpty ? 'no category' : category,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              style: muted,
            ),
          ),
      ],
    );

    final options = widget.options;
    final choice = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: IcueDropdown<String>(
            label: 'Category',
            value: _chosen,
            items: [
              // The sheet's own categories first, then the library's others.
              for (final category in {..._used.keys, ...?options})
                DropdownMenuItem(
                  value: category,
                  child: Text(category.isEmpty ? 'No category' : category),
                ),
            ],
            onChanged: options == null
                ? null
                : (chosen) => setState(() => _chosen = chosen ?? _chosen),
          ),
        ),
        const SizedBox(width: 8),
        IcueButton(
          label: 'Apply to all',
          leadingIcon: Icons.check_rounded,
          onPressed: _apply,
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: context.isWide
          ? Row(
              children: [
                Expanded(child: facts),
                const SizedBox(width: 24),
                SizedBox(width: 380, child: choice),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [facts, const SizedBox(height: 12), choice],
            ),
    );
  }
}
