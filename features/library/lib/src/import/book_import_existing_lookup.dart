import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/services/library_service.dart';
import 'package:school_library/src/services/title_identity.dart';

/// Looks a sheet's barcodes and books up in the library, remembering what it already asked, so
/// checking the file again after every fix reads only what is new.
class BookImportExistingLookup {
  BookImportExistingLookup(this._service);

  final LibraryService _service;
  final _checkedBarcodes = <String>{};
  final _takenBarcodes = <String, String>{};
  final _checkedTitleKeys = <String>{};
  final _titles = <String, ({String id, int held})>{};

  /// Drops what was looked up (a new file, or copies added since).
  void forget() {
    _checkedBarcodes.clear();
    _takenBarcodes.clear();
    _checkedTitleKeys.clear();
    _titles.clear();
  }

  /// What the library already holds of [plan] in [libraryId]; [progress] names each slow step.
  Future<BookImportExisting> check(
    BookImportPlan plan,
    String libraryId,
    Future<void> Function(String message) progress,
  ) async {
    final barcodes = {
      for (final book in plan.books)
        for (final copy in book.copies) ?copy.barcode,
    }.difference(_checkedBarcodes);
    if (barcodes.isNotEmpty) {
      await progress(
        'Checking ${barcodes.length} barcodes against the library…',
      );
      _takenBarcodes.addAll(await _service.existingBarcodes(barcodes.toList()));
      _checkedBarcodes.addAll(barcodes);
    }
    final titleKeys = {
      for (final book in plan.books) titleIdentityKey(book.book),
    }.difference(_checkedTitleKeys);
    if (titleKeys.isNotEmpty) {
      await progress(
        'Checking ${titleKeys.length} books against the catalogue…',
      );
      _titles.addAll(
        await _service.existingTitles(titleKeys.toList(), libraryId),
      );
      _checkedTitleKeys.addAll(titleKeys);
    }
    return BookImportExisting(
      titles: {..._titles},
      barcodes: {..._takenBarcodes},
    );
  }
}
