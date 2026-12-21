import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_library/src/models/library_imports.dart';

/// The user's imports whose page closed before the end: their books are saved but not yet counted
/// or searchable. Finishing does that now; otherwise the daily job does it within a day.
class BookImportUnfinishedCard extends StatelessWidget {
  const BookImportUnfinishedCard({
    required this.imports,
    required this.onFinish,
    this.busy = false,
    super.key,
  });

  final List<LibraryImport> imports;
  final void Function(LibraryImport record) onFinish;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return IcueFormSectionCard(
      title: 'Unfinished imports',
      icon: Icons.pending_actions_outlined,
      children: [
        const Text(
          'These books are saved, but they do not show in search or in the book counts until the import is finished. '
          'Unfinished imports are also finished automatically once a day.',
        ),
        const SizedBox(height: 8),
        for (final record in imports)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.description_outlined),
            title: Text(record.fileName),
            subtitle: Text(
              record.createdAt == null
                  ? 'Started just now'
                  : 'Started ${record.createdAt!.toNumericDateTime()}',
            ),
            trailing: TextButton(
              onPressed: busy ? null : () => onFinish(record),
              child: const Text('Finish import'),
            ),
          ),
      ],
    );
  }
}
