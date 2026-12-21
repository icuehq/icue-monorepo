import 'package:material_ui/material_ui.dart';

/// Says how many values the user changed on the import page (fixes, merges) and puts the
/// sheet's own values back on request.
class BookImportChangesBar extends StatelessWidget {
  const BookImportChangesBar({
    required this.changedCount,
    required this.onUndo,
    super.key,
  });

  final int changedCount;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.edit_note_rounded, size: 20, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'You changed $changedCount ${changedCount == 1 ? 'value' : 'values'} on this page. '
              'Your spreadsheet file is not changed.',
              style: theme.textTheme.bodySmall,
            ),
          ),
          TextButton(onPressed: onUndo, child: const Text('Undo my changes')),
        ],
      ),
    );
  }
}
