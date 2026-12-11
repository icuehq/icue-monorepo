import 'package:flutter_test/flutter_test.dart';
import 'package:school_library/school_library.dart';
import 'package:school_library/src/export/catalogue_export.dart';
import 'package:school_library/src/import/spreadsheet.dart';

LibraryBook _book({
  String title = 'Wings of Fire',
  List<int> classIds = const [],
  bool active = true,
}) => LibraryBook(
  id: 'book-1',
  title: title,
  authors: const ['A. P. J. Abdul Kalam', 'Arun Tiwari'],
  publisher: 'Universities Press',
  year: 1999,
  categoryId: 'category-1',
  classIds: classIds,
  libraryIds: const ['library-1', 'library-2'],
  copyCount: 4,
  availableCopies: 3,
  shelf: 'B-2',
  keywords: const [],
  active: active,
);

List<List<String>> _rows(List<LibraryBook> books) => catalogueExportRows(
  books,
  categoryName: (id) => id == 'category-1' ? 'Biography' : id,
  className: (id) => 'Class $id',
  libraryName: (id) => id == 'library-1' ? 'Main' : 'Junior',
);

void main() {
  test('writes the header and one row per title with names, not ids', () {
    final rows = _rows([
      _book(classIds: const [5, 6]),
    ]);

    expect(rows.first, catalogueExportHeader);
    expect(rows[1], [
      'Wings of Fire',
      '',
      'A. P. J. Abdul Kalam, Arun Tiwari',
      'Universities Press',
      '',
      '1999',
      '',
      'Biography',
      'Class 5, Class 6',
      'Main, Junior',
      'B-2',
      '4',
      '3',
      'Active',
    ]);
  });

  test('a title for no particular class reads All and inactive is named', () {
    final row = _rows([_book(active: false)])[1];

    expect(row[catalogueExportHeader.indexOf('Classes')], 'All');
    expect(row[catalogueExportHeader.indexOf('Status')], 'Inactive');
  });

  test('the workbook reads back as the same rows', () {
    final rows = _rows([_book(), _book(title: 'Malgudi Days')]);

    expect(
      readSheetRows('books.xlsx', catalogueWorkbook(rows)),
      rows.map((row) => [...row]).toList(),
    );
  });
}
