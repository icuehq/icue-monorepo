import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_library/src/import/book_import.dart';

/// One row with a problem: which book, what the sheet says, and a box to type (or choose) the
/// right value, with a one-click suggestion when there is one.
class BookImportProblemRowTile extends StatefulWidget {
  const BookImportProblemRowTile({
    required this.row,
    required this.column,
    required this.options,
    required this.canClear,
    required this.onFix,
    super.key,
  });

  final BookImportProblemRow row;

  /// Template column key of the value to change.
  final String column;

  /// Values to choose from instead of typing, such as category names.
  final List<String>? options;
  final bool canClear;
  final ValueChanged<String> onFix;

  @override
  State<BookImportProblemRowTile> createState() =>
      _BookImportProblemRowTileState();
}

class _BookImportProblemRowTileState extends State<BookImportProblemRowTile> {
  late final _controller = TextEditingController(text: widget.row.value);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() => widget.onFix(_controller.text.trim());

  /// Applies the suggested value once the user confirms it.
  Future<void> _applySuggestion(String suggestion) async {
    final row = widget.row;
    final column = bookImportHeader(widget.column);
    final from = row.value ?? '';
    final confirmed = await IcueDialog.confirm(
      context,
      title: 'Use the suggested value?',
      message:
          'Row ${row.line} (${row.title.isEmpty ? 'no title' : row.title}): '
          '$column changes from "${from.isEmpty ? 'empty' : from}" to '
          '${suggestion.isEmpty ? 'empty' : '"$suggestion"'}.\n\n'
          'Only this import uses the new value; your spreadsheet file is not changed.',
      confirmLabel: suggestion.isEmpty ? 'Leave empty' : 'Use "$suggestion"',
    );
    if (confirmed && mounted) widget.onFix(suggestion);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final row = widget.row;
    final value = row.value ?? '';
    final column = bookImportHeader(widget.column);
    final options = widget.options;
    final suggestion = row.suggestion;

    final book = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: IcueStatusPill(
                label: 'Row ${row.line}',
                color: scheme.onSurfaceVariant,
                compact: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                row.title.isEmpty ? '(no title)' : row.title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'In your sheet',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: scheme.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: scheme.error.withValues(alpha: 0.3)),
              ),
              child: Text(
                value.isEmpty ? 'empty' : value,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.error,
                  fontWeight: FontWeight.w700,
                  fontStyle: value.isEmpty ? FontStyle.italic : null,
                  decoration: value.isEmpty ? null : TextDecoration.lineThrough,
                  decorationColor: scheme.error,
                ),
              ),
            ),
            if (row.note case final note?)
              Text(
                note,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ],
    );

    final input = options != null
        ? IcueDropdown<String>(
            hintText: 'Choose $column',
            items: [
              for (final option in options)
                DropdownMenuItem(value: option, child: Text(option)),
            ],
            onChanged: (chosen) {
              if (chosen != null) widget.onFix(chosen);
            },
          )
        : Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: icueInputDecoration(
                    hintText: widget.canClear
                        ? 'Type $column, or leave empty'
                        : 'Type $column',
                  ),
                  onSubmitted: (_) => _save(),
                ),
              ),
              const SizedBox(width: 8),
              // Active once the value is changed, so it is clear what still needs typing.
              ValueListenableBuilder(
                valueListenable: _controller,
                builder: (context, typed, _) => IcueButton(
                  label: 'Save',
                  leadingIcon: Icons.check_rounded,
                  size: IcueButtonSize.small,
                  onPressed: typed.text.trim() == value.trim() ? null : _save,
                ),
              ),
            ],
          );

    final quickFixes = [
      if (suggestion != null)
        ActionChip(
          avatar: const Icon(Icons.auto_fix_high_rounded, size: 16),
          label: Text(suggestion.isEmpty ? 'Leave empty' : 'Use "$suggestion"'),
          onPressed: () => _applySuggestion(suggestion),
        ),
      if (widget.canClear && suggestion != '' && value.isNotEmpty)
        ActionChip(
          avatar: const Icon(Icons.backspace_outlined, size: 16),
          label: const Text('Leave empty'),
          onPressed: () => widget.onFix(''),
        ),
    ];

    final fix = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        input,
        if (quickFixes.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: quickFixes),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: context.isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: book),
                const SizedBox(width: 24),
                SizedBox(width: 360, child: fix),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [book, const SizedBox(height: 10), fix],
            ),
    );
  }
}
