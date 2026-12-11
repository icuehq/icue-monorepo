import 'package:material_ui/material_ui.dart';
import 'package:school_library/src/import/book_import.dart';

/// What the import leaves out because the library already has it, and what it adds.
class BookImportExistingNotice extends StatelessWidget {
  const BookImportExistingNotice({required this.plan, super.key});

  final BookImportPlan plan;

  /// Skipped rows listed by name; the rest are counted.
  static const _shownRows = 100;

  String _plural(int count, String one, String many) =>
      '$count ${count == 1 ? one : many}';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final skipped = plan.alreadyAvailable;
    final newBooks = plan.books.length - plan.catalogueBookCount;
    final lines = [
      if (skipped.isNotEmpty)
        '${_plural(skipped.length, 'row is', 'rows are')} already in this library and will be skipped.',
      if (plan.catalogueBookCount > 0)
        '${_plural(plan.catalogueBookCount, 'book is', 'books are')} already in the catalogue and will get only their new copies.',
      if (plan.books.isEmpty)
        'Nothing new to import: every row is already in the library.'
      else
        'Adding ${_plural(newBooks, 'new book', 'new books')} and ${_plural(plan.copyCount, 'new copy', 'new copies')} in all.',
    ];
    // A Material, not a coloured box: the expansion tile's ListTiles paint their ink on it.
    return Material(
      color: scheme.secondaryContainer,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  line,
                  style: TextStyle(color: scheme.onSecondaryContainer),
                ),
              ),
            if (skipped.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Rows already in the library'),
                children: [
                  for (final row in skipped.take(_shownRows))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(row.title),
                      leading: Text('Row ${row.line}'),
                    ),
                  if (skipped.length > _shownRows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text('and ${skipped.length - _shownRows} more'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
