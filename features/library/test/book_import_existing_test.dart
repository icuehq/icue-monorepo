import 'package:flutter_test/flutter_test.dart';
import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/services/title_identity.dart';

BookImportCopy _copy(int line, [String? barcode]) => BookImportCopy(
  line: line,
  barcode: barcode,
  libraryId: 'main',
  shelf: null,
  condition: 'good',
  price: 0,
  date: null,
);

BookImportBook _book(String title, List<BookImportCopy> copies) =>
    BookImportBook(
      firstLine: copies.first.line,
      title: title,
      book: {
        'title': title,
        'authors': ['Kalam'],
        'edition': null,
        'publisher': null,
        'year': null,
      },
      categoryId: 'category-1',
      categoryLabel: 'General',
      identity: title,
    )..copies.addAll(copies);

String _key(String title) => titleIdentityKey({
  'title': title,
  'authors': ['Kalam'],
});

void main() {
  test('re-importing the same file adds nothing', () {
    final plan =
        BookImportPlan([
          _book('Wings of Fire', [_copy(2), _copy(3), _copy(4)]),
        ], const []).withExisting(
          BookImportExisting(
            titles: {_key('Wings of Fire'): (id: 't1', held: 3)},
          ),
        );
    expect(plan.books, isEmpty);
    expect(plan.alreadyAvailable.map((row) => row.line), [2, 3, 4]);
    expect(plan.catalogueBookCount, 0);
  });

  test('a book in the catalogue gets only the rows beyond its copies; new books stay whole', () {
    final plan =
        BookImportPlan([
          _book('Wings of Fire', [
            _copy(2),
            _copy(3),
            _copy(4),
            _copy(5),
            _copy(6),
          ]),
          _book('Godan', [_copy(7), _copy(8)]),
        ], const []).withExisting(
          BookImportExisting(
            titles: {_key('Wings of Fire'): (id: 't1', held: 3)},
          ),
        );
    expect(plan.alreadyAvailable.map((row) => row.line), [2, 3, 4]);
    expect(plan.books.first.copies.map((copy) => copy.line), [5, 6]);
    expect(plan.books.last.copies.map((copy) => copy.line), [7, 8]);
    // The import writes to the title the check found, without looking it up again.
    expect(plan.books.map((book) => book.catalogueId), ['t1', null]);
    expect(plan.catalogueBookCount, 1);
    expect(plan.copyCount, 4);
  });

  test(
    'barcodes: same title skipped, other title an issue, new ones added',
    () {
      final plan =
          BookImportPlan([
            _book('Wings of Fire', [
              _copy(2, 'A1'),
              _copy(3, 'B1'),
              _copy(4, 'N1'),
              _copy(5),
              _copy(6),
            ]),
          ], const []).withExisting(
            BookImportExisting(
              titles: {_key('Wings of Fire'): (id: 't1', held: 2)},
              barcodes: {'A1': 't1', 'B1': 'other'},
            ),
          );
      // A1 is one of the 2 held copies, so one row without a barcode (row 5) is the other.
      expect(plan.alreadyAvailable.map((row) => row.line), [2, 5]);
      expect(plan.issues.map((issue) => issue.line), [3]);
      expect(plan.books.single.copies.map((copy) => copy.line), [4, 6]);
    },
  );
}
