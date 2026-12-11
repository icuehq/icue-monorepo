import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_library/src/import/book_import.dart';

/// Lists the sheet's columns and values that differ from the template, each with what it is
/// taken as, so the user can confirm or change it before importing.
class BookImportMatchCard extends StatelessWidget {
  const BookImportMatchCard({
    required this.plan,
    required this.enabled,
    required this.onColumn,
    required this.onValue,
    this.onCreateCategory,
    super.key,
  });

  final BookImportPlan plan;
  final bool enabled;

  /// A sheet header and the template column key it holds (`''`: not imported).
  final void Function(String header, String key) onColumn;

  /// A column key, the sheet value and the chosen option (`''`: leave empty).
  final void Function(String column, String sheetValue, String option) onValue;

  /// Opens the new-category form for a category name the library does not have.
  final void Function(String name)? onCreateCategory;

  static const _ignore = '';

  static const _first = 'category';

  static const _valueTitles = {
    'condition': 'Condition',
    'category': 'Category',
    'classes': 'Classes',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final columns = [
      for (final column in plan.columns)
        if (!column.isExact) column,
    ];
    final waiting = plan.unmatchedCount + plan.columnProblems.length;
    final accent = waiting > 0 ? Colors.orange.shade800 : scheme.primary;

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
              Icon(Icons.rule_rounded, color: accent, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  waiting > 0
                      ? 'Match your sheet: $waiting ${waiting == 1 ? 'choice' : 'choices'} needed'
                      : 'Your sheet is matched. Check the choices below',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Your sheet uses some names or values the library does not know. '
            'Choose what each one means. Suggested choices are filled in; change them if they are wrong.',
            style: theme.textTheme.bodySmall,
          ),
          // Category choices come first: they often need a new category created before anything else.
          ..._values(_first, _valueTitles[_first]!),
          for (final problem in plan.columnProblems) ...[
            const SizedBox(height: 8),
            Text(
              problem,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (columns.isNotEmpty) ...[
            const _SectionTitle('Columns'),
            for (final column in columns)
              _MatchRow(
                key: ValueKey('column|${column.header}|${column.key}'),
                sheetValue: column.header,
                caption: 'Column in your sheet',
                isWaiting: false,
                isSuggested: column.key != null && !column.isChosen,
                value: column.key ?? _ignore,
                enabled: enabled,
                items: [
                  const DropdownMenuItem(
                    value: _ignore,
                    child: Text('Do not import'),
                  ),
                  for (final template in bookImportColumns)
                    DropdownMenuItem(
                      value: template.key,
                      child: Text(template.header),
                    ),
                ],
                onChanged: (key) => onColumn(column.header, key),
              ),
          ],
          if (plan.unknownAuthorLines case final lines
              when lines.isNotEmpty) ...[
            const _SectionTitle('Authors'),
            Text(
              '${lines.length} ${lines.length == 1 ? 'row has' : 'rows have'} no author and will be saved with the author "$unknownAuthor" '
              '(${_rowList(lines)}). Fill in the Authors column and upload again to use the real names.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          for (final MapEntry(key: field, value: title) in _valueTitles.entries)
            if (field != _first) ..._values(field, title),
        ],
      ),
    );
  }

  /// The rows asking what each of the sheet's [field] values means, under [title].
  List<Widget> _values(String field, String title) => [
    if (plan.values.any((match) => match.column == field)) ...[
      _SectionTitle('$title values'),
      for (final match in plan.values)
        if (match.column == field)
          _MatchRow(
            key: ValueKey('value|$field|${match.sheetValue}|${match.chosen}'),
            sheetValue: match.sheetValue,
            caption:
                '${match.lines.length} ${match.lines.length == 1 ? 'row' : 'rows'}, first on row ${match.lines.first}',
            isWaiting: match.chosen == null,
            isSuggested: match.isSuggested,
            value: match.chosen,
            enabled: enabled,
            items: [
              if (match.canLeaveEmpty)
                const DropdownMenuItem(
                  value: _ignore,
                  child: Text('Leave empty'),
                ),
              for (final option in match.options)
                DropdownMenuItem(
                  value: option.value,
                  child: Text(option.label),
                ),
            ],
            onChanged: (option) => onValue(field, match.sheetValue, option),
            action: field == 'category' && onCreateCategory != null
                ? IcueButton(
                    label: 'Create category "${match.sheetValue}"',
                    leadingIcon: Icons.add_rounded,
                    variant: IcueButtonVariant.outline,
                    size: IcueButtonSize.small,
                    onPressed: enabled
                        ? () => onCreateCategory!(match.sheetValue)
                        : null,
                  )
                : null,
          ),
    ],
  ];
}

/// `row 13, 15, 16 and 79 more` for [lines].
String _rowList(List<int> lines) {
  const shown = 8;
  final listed = lines.take(shown).join(', ');
  final more = lines.length - shown;
  return '${lines.length == 1 ? 'row' : 'rows'} $listed${more > 0 ? ' and $more more' : ''}';
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 4),
    child: Text(
      title,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

/// One sheet name or value and the dropdown choosing what it is taken as.
class _MatchRow extends StatelessWidget {
  const _MatchRow({
    required this.sheetValue,
    required this.caption,
    required this.isWaiting,
    required this.isSuggested,
    required this.value,
    required this.enabled,
    required this.items,
    required this.onChanged,
    this.action,
    super.key,
  });

  /// Shown under the dropdown, such as a button creating the missing option.
  final Widget? action;

  final String sheetValue;
  final String caption;
  final bool isWaiting;
  final bool isSuggested;
  final String? value;
  final bool enabled;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final highlight = isWaiting ? scheme.error : Colors.orange.shade800;
    final sheet = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: highlight.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            '"$sheetValue"',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: highlight,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          isWaiting
              ? '$caption · choose one'
              : isSuggested
              ? '$caption · suggested'
              : caption,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    final field = IcueDropdown<String>(
      value: value,
      items: items,
      hintText: 'Choose what this means',
      onChanged: enabled
          ? (chosen) {
              if (chosen != null) onChanged(chosen);
            }
          : null,
    );
    final dropdown = action == null
        ? field
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              field,
              const SizedBox(height: 6),
              Text(
                'Not in the list?',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              action!,
            ],
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: context.isWide
          ? Row(
              children: [
                Expanded(child: sheet),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Expanded(child: dropdown),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [sheet, const SizedBox(height: 6), dropdown],
            ),
    );
  }
}
