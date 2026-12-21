import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_library/src/import/book_import_duplicates.dart';
import 'package:school_library/src/ui/catalogue/widgets/book_import_duplicate_group.dart';

/// Books in the sheet that look like one book typed differently, one
/// [BookImportDuplicateGroup] each, with merge-all and keep-all-separate shortcuts.
class BookImportDuplicatesCard extends StatelessWidget {
  const BookImportDuplicatesCard({
    required this.duplicates,
    required this.onMerge,
    required this.onKeepApart,
    super.key,
  });

  final List<BookImportDuplicate> duplicates;

  /// Cells that turn the merged books' copies into copies of the kept book, and the
  /// [BookImportDuplicate.key]s of what is left that the user says are different books.
  final void Function(List<(int, String, String)> cells, List<String> keptApart)
  onMerge;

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
        ...mergeCells(duplicate.books, duplicate.books.first),
    ], const []);
  }

  Future<void> _keepAllApart(BuildContext context) async {
    final confirmed = await IcueDialog.confirm(
      context,
      title: 'Keep all as separate books?',
      message:
          'Every book in these ${duplicates.length} groups is imported as its own book, '
          'spelled as in your sheet.',
      confirmLabel: 'Keep all separate',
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
        color: accent.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.difference_outlined, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      count == 1
                          ? 'Check 1 possible duplicate'
                          : 'Check $count possible duplicates',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'These titles are almost the same, probably a typing slip. For each row '
                      'choose Keep for the right spelling, Merge to add its copies to that book, '
                      'or Separate if it is a different book (another edition or year).',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (count > 1) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                IcueButton(
                  label: 'Merge all',
                  leadingIcon: Icons.merge_rounded,
                  variant: IcueButtonVariant.outline,
                  size: IcueButtonSize.small,
                  onPressed: () => _mergeAll(context),
                ),
                IcueButton(
                  label: 'Keep all separate',
                  leadingIcon: Icons.call_split_rounded,
                  variant: IcueButtonVariant.ghost,
                  size: IcueButtonSize.small,
                  onPressed: () => _keepAllApart(context),
                ),
              ],
            ),
          ],
          for (final (index, duplicate) in duplicates.indexed) ...[
            const SizedBox(height: 14),
            BookImportDuplicateGroup(
              key: ValueKey(duplicate.key),
              number: index + 1,
              total: count,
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
