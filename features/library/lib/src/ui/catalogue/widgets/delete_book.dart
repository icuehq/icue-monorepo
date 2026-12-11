import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_library/school_library.dart';

/// Asks before deleting [book] with its copies, then deletes it. The server refuses a book that was
/// ever borrowed (the librarian marks it inactive instead); the reason is shown as a toast.
Future<void> confirmDeleteBook(BuildContext context, LibraryBook book) async {
  final provider = context.read<LibraryProvider>();
  final copies = book.copyCount;
  final copiesLine = switch (copies) {
    0 => 'It has no copies.',
    1 => 'Its 1 copy will be deleted too.',
    _ => 'All $copies copies will be deleted too.',
  };
  final confirmed = await IcueDialog.confirm(
    context,
    title: 'Delete book?',
    message:
        '"${book.title}" will be removed from the catalogue. $copiesLine '
        'This cannot be undone.\n\n'
        'Books that have been borrowed cannot be deleted; mark them inactive instead.',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;
  final deleted = await provider.deleteBook(book.id);
  if (!context.mounted) return;
  if (deleted) {
    IcueToast.success(context, '"${book.title}" deleted');
  } else {
    IcueToast.error(
      context,
      provider.errorMessage ?? 'The book could not be deleted',
    );
  }
}
