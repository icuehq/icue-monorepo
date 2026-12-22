import 'package:icue_ui/icue_ui.dart';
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final message = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: scheme.error),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This book is already in the catalogue',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'The title, first author, edition, publisher and year all match. '
                'Add your copies to the existing book.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        IcueButton(
          label: 'Open book',
          onPressed: onOpen,
          variant: IcueButtonVariant.outline,
          size: IcueButtonSize.small,
        ),
        IcueButton(
          label: 'Add copies',
          onPressed: onAddCopies,
          size: IcueButtonSize.small,
          leadingIcon: Icons.add_rounded,
        ),
      ],
    );
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.error.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.error.withValues(alpha: 0.3)),
        ),
        child: context.isWide
            ? Row(
                children: [
                  Expanded(child: message),
                  const SizedBox(width: 16),
                  actions,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  message,
                  const SizedBox(height: 12),
                  // Lines up with the text, past the icon.
                  Padding(
                    padding: const EdgeInsets.only(left: 36),
                    child: actions,
                  ),
                ],
              ),
      ),
    );
  }
}
