import 'package:school_library/src/import/spreadsheet.dart';
import 'package:school_library/src/models/library_masters.dart';

/// Column headings of the catalogue download.
const catalogueExportHeader = [
  'Title',
  'Subtitle',
  'Authors',
  'Publisher',
  'Edition',
  'Year',
  'Language',
  'DDC',
  'Category',
  'Classes',
  'Libraries',
  'Shelf',
  'Accession numbers',
  'Total copies',
  'Available copies',
  'Status',
];

/// The catalogue download's rows, header first. Names come from the caller so
/// IDs never reach the sheet; a title for no particular class reads `All`.
List<List<String>> catalogueExportRows(
  List<LibraryBook> books, {
  required String Function(String id) categoryName,
  required String Function(int id) className,
  required String Function(String id) libraryName,
  required Map<String, List<String>> accessionNumbers,
}) => [
  catalogueExportHeader,
  for (final book in books)
    [
      book.title,
      book.subtitle ?? '',
      book.authors.join(', '),
      book.publisher ?? '',
      book.edition ?? '',
      book.year?.toString() ?? '',
      book.language ?? '',
      book.ddc ?? '',
      book.categoryId.isEmpty ? '' : categoryName(book.categoryId),
      book.classIds.isEmpty ? 'All' : book.classIds.map(className).join(', '),
      book.libraryIds.map(libraryName).join(', '),
      book.shelf ?? '',
      accessionNumbers[book.id]?.join(', ') ?? '',
      '${book.copyCount}',
      '${book.availableCopies}',
      if (book.active) 'Active' else 'Inactive',
    ],
];

/// The catalogue download as an `.xlsx` workbook with one sheet.
List<int> catalogueWorkbook(List<List<String>> rows) =>
    buildXlsx({'Books': rows});
