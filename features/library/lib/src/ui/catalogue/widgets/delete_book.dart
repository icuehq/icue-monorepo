import 'package:icue_ui/icue_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_library/school_library.dart';

/// Asks before deleting [book] with its copies, then deletes it. A book held in several libraries is
/// deleted from the one the user picks, or from all of them. The server refuses a book that was
/// ever borrowed (the librarian marks it inactive instead); the reason is shown as a toast.
Future<void> confirmDeleteBook(BuildContext context, LibraryBook book) async {
  final provider = context.read<LibraryProvider>();
  SchoolLibrary? schoolLibrary;
  if (book.libraryIds.length > 1) {
    final visible = [
      for (final library in provider.libraries)
        if (book.libraryIds.contains(library.id)) library,
    ];
    // A librarian sees only their own libraries, so the book may also be in ones they cannot delete from.
    final seesAll = visible.length == book.libraryIds.length;
    if (visible.length == 1) {
      schoolLibrary = visible.single;
    } else {
      final choice = await _pickLibrary(context, visible, offerAll: seesAll);
      if (choice == null || !context.mounted) return;
      schoolLibrary = choice.library;
    }
  }
  final copies = book.copyCount;
  final copiesLine = switch (copies) {
    0 => 'It has no copies.',
    1 => 'Its 1 copy will be deleted too.',
    _ => 'All $copies copies will be deleted too.',
  };
  final confirmed = await IcueDialog.confirm(
    context,
    title: schoolLibrary == null
        ? 'Delete book?'
        : 'Delete from ${schoolLibrary.name}?',
    message: schoolLibrary == null
        ? '"${book.title}" will be removed from the catalogue. $copiesLine '
              'This cannot be undone.\n\n'
              'Books that have been borrowed cannot be deleted; mark them inactive instead.'
        : 'All copies of "${book.title}" in ${schoolLibrary.name} will be deleted. '
              'The book stays in its other libraries. This cannot be undone.\n\n'
              'Copies that have been borrowed cannot be deleted; mark them withdrawn instead.',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;
  final deleted = await provider.deleteBook(
    book.id,
    libraryId: schoolLibrary?.id,
  );
  if (!context.mounted) return;
  if (deleted) {
    IcueToast.success(
      context,
      '"${book.title}" deleted${schoolLibrary == null ? '' : ' from ${schoolLibrary.name}'}',
    );
  } else {
    IcueToast.error(
      context,
      provider.errorMessage ?? 'The book could not be deleted',
    );
  }
}

/// The library to delete from, with a null `library` for all of them; null when dismissed.
Future<({SchoolLibrary? library})?> _pickLibrary(
  BuildContext context,
  List<SchoolLibrary> libraries, {
  required bool offerAll,
}) => showDialog<({SchoolLibrary? library})>(
  context: context,
  builder: (context) => SimpleDialog(
    title: const Text('Delete from which library?'),
    children: [
      for (final schoolLibrary in libraries)
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, (library: schoolLibrary)),
          child: Text(schoolLibrary.name),
        ),
      if (offerAll)
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, (library: null)),
          child: const Text('All libraries'),
        ),
    ],
  ),
);
