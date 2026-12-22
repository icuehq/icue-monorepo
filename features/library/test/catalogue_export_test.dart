import 'package:archive/archive.dart';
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
  accessionNumbers: const {
    'book-1': ['101', '102'],
  },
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
      '',
      'Biography',
      'Class 5, Class 6',
      'Main, Junior',
      'B-2',
      '101, 102',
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

  test('the workbook reads back as the same rows', () async {
    final rows = _rows([_book(), _book(title: 'Malgudi Days')]);

    expect(
      await readSheetRows('books.xlsx', catalogueWorkbook(rows)),
      rows.map((row) => [...row]).toList(),
    );
  });

  test('reads an Excel-saved sheet: shared, rich-text, empty strings and empty shared cells', () async {
    // Excel keeps cell text in sharedStrings.xml, unlike the inline strings the app writes.
    const workbook =
        '<workbook xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets><sheet name="Copies" sheetId="1" r:id="rId1"/></sheets></workbook>';
    const relations =
        '<Relationships><Relationship Id="rId1" Target="worksheets/sheet1.xml"/></Relationships>';
    const shared =
        '<sst><si><t>Wings of Fire</t></si>'
        '<si><r><rPr><b/></rPr><t>Kalam</t></r><r><t xml:space="preserve"> &amp; Tiwari</t></r></si>'
        '<si/><si><t>B-12</t></si></sst>';
    const sheet =
        '<worksheet><sheetData>'
        '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c><c r="C1"/>'
        '<c r="D1" t="s"><v>2</v></c><c r="E1"><v>1999.0</v></c></row>'
        '<row r="2"><c r="A2" t="s"/><c r="B2" t="s"><v>3</v></c></row>'
        '</sheetData></worksheet>';
    final bytes = ZipEncoder().encode(
      Archive()
        ..add(ArchiveFile.string('xl/workbook.xml', workbook))
        ..add(ArchiveFile.string('xl/_rels/workbook.xml.rels', relations))
        ..add(ArchiveFile.string('xl/sharedStrings.xml', shared))
        ..add(ArchiveFile.string('xl/worksheets/sheet1.xml', sheet)),
    );

    expect(await readSheetRows('books.xlsx', bytes), [
      ['Wings of Fire', 'Kalam & Tiwari', '', '', '1999'],
      ['', 'B-12'],
    ]);
  });
}
