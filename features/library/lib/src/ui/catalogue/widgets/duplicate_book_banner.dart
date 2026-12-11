import 'package:material_ui/material_ui.dart';

/// Shown in the book form when the typed book is already in the catalogue: it cannot be saved
/// again, so the librarian adds copies to the existing one or opens it.
class DuplicateBookBanner extends StatelessWidget {
  const DuplicateBookBanner({
    required this.onAddCopies,
    required this.onOpen,
    super.key,
  });

  final VoidCallback onAddCopies;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'This book already exists in the catalogue (same title, first author, edition, '
            'publisher and year). Add the new copies to it instead.',
            style: TextStyle(color: scheme.onErrorContainer),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onAddCopies,
                icon: const Icon(Icons.add),
                label: const Text('Add copies to it'),
              ),
              OutlinedButton(onPressed: onOpen, child: const Text('Open book')),
            ],
          ),
        ],
      ),
    );
  }
}
