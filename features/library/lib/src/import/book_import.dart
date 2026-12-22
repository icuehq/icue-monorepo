import 'package:icue_ui/icue_ui.dart';
import 'package:school_library/src/import/book_import_duplicates.dart';
import 'package:school_library/src/import/book_import_matching.dart';
import 'package:school_library/src/import/import_pacer.dart';
import 'package:school_library/src/import/spreadsheet.dart';
import 'package:school_library/src/services/title_identity.dart';

/// One column of the import sheet. A row is one physical copy.
class BookImportColumn {
  const BookImportColumn(
    this.key,
    this.header,
    this.help,
    this.example, {
    this.required = false,
  });

  final String key;
  final String header;
  final String help;
  final String example;
  final bool required;
}

const bookImportColumns = [
  BookImportColumn(
    'barcode',
    'Barcode',
    'The barcode already on the book, different on every row. Leave empty to use the accession number, or have the system issue one.',
    'BC-0001',
  ),
  BookImportColumn(
    'accessionNumber',
    'Accession number',
    'Optional. The number in the library\'s accession register, different on every row. With no barcode it is also the barcode.',
    'ACC-0001',
  ),
  BookImportColumn(
    'title',
    'Title',
    'Book title, up to 200 characters.',
    'Wings of Fire',
    required: true,
  ),
  BookImportColumn(
    'authors',
    'Authors',
    'One to 10 authors; separate several with a semicolon (;). Empty means $unknownAuthor.',
    'A. P. J. Abdul Kalam; Arun Tiwari',
  ),
  BookImportColumn(
    'category',
    'Category',
    'Name of a Library category. For a subcategory write Parent > Child.',
    'Biography',
    required: true,
  ),
  BookImportColumn(
    'shelf',
    'Shelf',
    'Shelf or rack of the copy. Optional.',
    'B-12',
  ),
  BookImportColumn(
    'condition',
    'Condition',
    'good, fair or poor. Empty means good.',
    'good',
  ),
  BookImportColumn(
    'price',
    'Price',
    'Price paid for the copy, in rupees. Optional.',
    '250',
  ),
  BookImportColumn(
    'acquiredDate',
    'Purchase Date',
    'Date the copy was purchased, as 31/03/2024 or 2024-03-31. Empty means today.',
    '31/03/2024',
  ),
  BookImportColumn(
    'subtitle',
    'Subtitle',
    'Optional. Taken from the first row of the book.',
    'An Autobiography',
  ),
  BookImportColumn('publisher', 'Publisher', 'Optional.', 'Universities Press'),
  BookImportColumn('edition', 'Edition', 'Optional.', '1st'),
  BookImportColumn(
    'year',
    'Year',
    'Publication year, four digits. Optional.',
    '1999',
  ),
  BookImportColumn('language', 'Language', 'Optional.', 'English'),
  BookImportColumn('pages', 'Pages', 'Number of pages. Optional.', '180'),
  BookImportColumn(
    'ddc',
    'DDC',
    'Dewey Decimal Classification number for the title. Optional.',
    '823.914',
  ),
  BookImportColumn(
    'classes',
    'Classes',
    'Class names exactly as in the ERP, separated by ;. Empty means a book for any class.',
    'Class 8; Class 9',
  ),
  BookImportColumn(
    'keywords',
    'Keywords',
    'Search words separated by ;. Optional.',
    'autobiography; science',
  ),
];

/// The author a row with none is saved with.
const unknownAuthor = 'Unknown';

/// Most copies one `LibraryWrites.addCopies` transaction takes.
const bookImportBatchLimit = 200;

/// Copies of [batchesPerBook] (each book's `addCopies` inputs) that wait for a system barcode.
int awaitingBarcodes(List<List<Map<String, Object?>>> batchesPerBook) => [
  for (final batches in batchesPerBook)
    for (final batch in batches)
      if (batch['barcodes'] == null) batch['quantity']! as int,
].fold(0, (total, quantity) => total + quantity);

/// [batchesPerBook] with [codes] (reserved for the whole import, in order) given to the copies that
/// wait for a system barcode, as `reservedBarcodes`; batches with sheet barcodes are unchanged.
List<List<Map<String, Object?>>> withReservedBarcodes(
  List<List<Map<String, Object?>>> batchesPerBook,
  List<String> codes,
) {
  var next = 0;
  return [
    for (final batches in batchesPerBook)
      [
        for (final batch in batches)
          if (batch['barcodes'] != null)
            batch
          else
            {
              ...batch,
              'reservedBarcodes': codes.sublist(
                next,
                next += batch['quantity']! as int,
              ),
            },
      ],
  ];
}

/// Most data rows (copies) one import takes.
const bookImportMaxRows = 50000;

/// One checked copy row.
class BookImportCopy {
  const BookImportCopy({
    required this.line,
    required this.barcode,
    required this.accessionNumber,
    required this.libraryId,
    required this.shelf,
    required this.condition,
    required this.price,
    required this.date,
  });

  /// Row number in the sheet (the header is row 1).
  final int line;

  /// Null when the sheet leaves it empty: the system issues one on import.
  final String? barcode;

  /// Null when the sheet leaves it empty. Without a sheet barcode it is the [barcode].
  final String? accessionNumber;
  final String libraryId;
  final String? shelf;
  final String condition;
  final double price;
  final String? date;

  String get barcodeLabel => barcode ?? 'Auto';
}

/// A title and the copies the sheet lists for it (rows with the same title, first author,
/// edition, publisher and year).
class BookImportBook {
  BookImportBook({
    required this.firstLine,
    required this.title,
    required this.book,
    required this.categoryId,
    required this.categoryLabel,
    required this.identity,
    this.catalogueId,
  });

  /// The catalogue title these copies go to, when the file check found it there; null: a new title.
  final String? catalogueId;

  /// What makes rows one book: title, first author, edition, publisher and year as [importKey]s.
  final String identity;

  final int firstLine;
  final String title;
  final String categoryId;

  /// The category's name as the import page offers it (`Parent > Child`).
  final String categoryLabel;

  /// The fields `LibraryWrites.saveBook` takes.
  final Map<String, Object?> book;
  final copies = <BookImportCopy>[];

  /// The Dewey number the sheet gives this book, if any.
  String? get ddc => book['ddc'] as String?;

  /// The accession numbers of its copies that have one, in row order.
  List<String> get accessionNumbers => [
    for (final copy in copies) ?copy.accessionNumber,
  ];

  /// First and last of [accessionNumbers] (`ACC-1 … ACC-9`), or null when no copy has one.
  String? get accessionLabel => switch (accessionNumbers) {
    [] => null,
    [final only] => only,
    [final first, ..., final last] => '$first … $last',
  };

  /// This book with only [kept] of its copies, going to [catalogueId] when it is in the catalogue.
  BookImportBook withCopies(List<BookImportCopy> kept, {String? catalogueId}) =>
      BookImportBook(
        firstLine: firstLine,
        title: title,
        book: book,
        categoryId: categoryId,
        categoryLabel: categoryLabel,
        identity: identity,
        catalogueId: catalogueId,
      )..copies.addAll(kept);

  /// The `LibraryWrites.addCopies` inputs (without `catalogueId`): one per library, at most
  /// [bookImportBatchLimit] copies each, with every copy's own shelf, condition, price and date.
  List<Map<String, Object?>> get copyBatches {
    final byLibrary = <String, List<BookImportCopy>>{};
    for (final copy in copies) {
      // Copies with a sheet barcode and copies awaiting a generated one go in separate batches.
      byLibrary
          .putIfAbsent('${copy.libraryId}|${copy.barcode != null}', () => [])
          .add(copy);
    }
    return [
      for (final group in byLibrary.values)
        for (var start = 0; start < group.length; start += bookImportBatchLimit)
          () {
            final part = group.skip(start).take(bookImportBatchLimit).toList();
            return <String, Object?>{
              'libraryId': part.first.libraryId,
              'quantity': part.length,
              if (part.first.barcode != null)
                'barcodes': [for (final copy in part) copy.barcode],
              if (part.any((copy) => copy.accessionNumber != null))
                'accessionNumbers': [
                  for (final copy in part) copy.accessionNumber ?? '',
                ],
              'details': [
                for (final copy in part)
                  {
                    'shelf': copy.shelf,
                    'condition': copy.condition,
                    'price': copy.price,
                    'date': ?copy.date,
                  },
              ],
            };
          }(),
    ];
  }
}

/// Why a row cannot be imported, in words a librarian can act on: the [problem] (the same text
/// for every row with it, so rows group), how to [fix] it, and the [column] and sheet [value] at
/// fault, which the import page lets the user change in place.
class BookImportError {
  const BookImportError({
    required this.problem,
    required this.fix,
    required this.column,
    this.value,
    this.note,
    this.suggestion,
    this.options,
    this.firstCopyLine,
  });

  final String problem;
  final String fix;

  /// Template column key of the cell to change.
  final String column;
  final String? value;

  /// More about [value], such as the other row it clashes with.
  final String? note;

  /// A value that fixes the row, offered as a one-click fix.
  final String? suggestion;

  /// The values the cell may take, when it is a choice (category names).
  final List<String>? options;

  /// For a copy whose category differs from its book's, the row of the book's first copy.
  final int? firstCopyLine;
}

/// A row that cannot be imported, with why.
class BookImportIssue {
  const BookImportIssue(this.line, this.title, this.errors);

  final int line;
  final String title;
  final List<BookImportError> errors;
}

/// Every row with one problem, in sheet order.
class BookImportProblemGroup {
  BookImportProblemGroup(this.problem, this.fix, this.column, this.options);

  final String problem;
  final String fix;

  /// Template column key the problem is in.
  final String column;
  final List<String>? options;
  final rows = <BookImportProblemRow>[];

  /// The column may be left empty, so every row can be fixed by clearing it.
  bool get canClear => !const ['title', 'category'].contains(column);

  /// Every row has a suggested fix.
  bool get hasSuggestions => rows.every((row) => row.suggestion != null);

  /// Copies that disagree with their book's first copy, by the first copy's row, in sheet order.
  /// Empty unless every row is such a copy.
  Map<int, List<BookImportProblemRow>> get byFirstCopy =>
      rows.any((row) => row.firstCopyLine == null)
      ? const {}
      : {
          for (final row in rows)
            row.firstCopyLine!: [
              for (final other in rows)
                if (other.firstCopyLine == row.firstCopyLine) other,
            ],
        };
}

/// One row of a [BookImportProblemGroup].
typedef BookImportProblemRow = ({
  int line,
  String title,
  String? value,
  String? note,
  String? suggestion,
  int? firstCopyLine,
});

/// What the library already holds for a sheet, looked up before import.
class BookImportExisting {
  const BookImportExisting({this.titles = const {}, this.barcodes = const {}});

  /// The catalogue title with each identity key (`titleIdentityKey`), with its copies in the
  /// import's library.
  final Map<String, ({String id, int held})> titles;

  /// The title of each sheet barcode that already belongs to a copy.
  final Map<String, String> barcodes;
}

/// A sheet row that is already in the library, so the import skips it.
typedef BookImportSkippedRow = ({int line, String title});

class BookImportPlan {
  const BookImportPlan(
    this.books,
    this.issues, {
    this.columns = const [],
    this.columnProblems = const [],
    this.values = const [],
    this.unknownAuthorLines = const [],
    this.duplicates = const [],
    this.alreadyAvailable = const [],
    this.catalogueBookCount = 0,
  });

  /// Only what is new: books not in the catalogue, and the copies the library does not have yet.
  final List<BookImportBook> books;

  /// Rows already in the library ([withExisting]), left out of [books].
  final List<BookImportSkippedRow> alreadyAvailable;

  /// Books of [books] already in the catalogue, which only get new copies.
  final int catalogueBookCount;

  /// Books that look like one book typed differently; the user merges them or keeps them apart.
  final List<BookImportDuplicate> duplicates;

  /// Rows with no author, saved with [unknownAuthor].
  final List<int> unknownAuthorLines;
  final List<BookImportIssue> issues;

  /// What every sheet column is taken as.
  final List<BookImportColumnMatch> columns;

  /// Why the columns cannot be read yet (a required column missing or taken twice); rows are
  /// checked only once this is empty.
  final List<String> columnProblems;

  /// Sheet values the import does not know, each with the option it stands for.
  final List<BookImportValueMatch> values;

  /// Sheet values still waiting for the user's choice; their rows are not in [books] yet.
  int get unmatchedCount =>
      values.where((match) => match.chosen == null).length;

  /// Nothing left for the user to fix or choose.
  bool get isReady =>
      columnProblems.isEmpty &&
      issues.isEmpty &&
      unmatchedCount == 0 &&
      duplicates.isEmpty;

  /// This plan with only what the library does not hold yet. A row whose barcode is already a
  /// copy of the same title is skipped; a barcode on another title is an issue. The sheet lists
  /// what the library should have, so a book in the catalogue gets only the rows without a
  /// barcode beyond the copies it already has there (earliest rows count as the existing ones).
  BookImportPlan withExisting(BookImportExisting existing) {
    final kept = <BookImportBook>[];
    final skipped = <BookImportSkippedRow>[];
    final taken = <BookImportIssue>[];
    var catalogueBooks = 0;
    for (final book in books) {
      final title = existing.titles[titleIdentityKey(book.book)];
      final fresh = <BookImportCopy>[];
      var present = 0;
      for (final copy in book.copies) {
        final owner = copy.barcode == null
            ? null
            : existing.barcodes[copy.barcode];
        if (owner == null) {
          fresh.add(copy);
        } else if (owner == title?.id) {
          skipped.add((line: copy.line, title: book.title));
          present++;
        } else {
          taken.add(
            BookImportIssue(copy.line, book.title, [
              BookImportError(
                problem: 'Barcode is already used by a copy of another book',
                fix: 'Every copy needs its own barcode. Type a new one, or leave it empty and the system gives one.',
                column: 'barcode',
                value: copy.barcode,
              ),
            ]),
          );
        }
      }
      var alreadyHeld = title == null ? 0 : title.held - present;
      final added = <BookImportCopy>[];
      for (final copy in fresh) {
        if (copy.barcode == null && alreadyHeld > 0) {
          alreadyHeld--;
          skipped.add((line: copy.line, title: book.title));
        } else {
          added.add(copy);
        }
      }
      if (added.isEmpty) continue;
      if (title != null) catalogueBooks++;
      kept.add(book.withCopies(added, catalogueId: title?.id));
    }
    return BookImportPlan(
      kept,
      [...issues, ...taken]
        ..sort((first, second) => first.line.compareTo(second.line)),
      columns: columns,
      columnProblems: columnProblems,
      values: values,
      unknownAuthorLines: unknownAuthorLines,
      duplicates: duplicates,
      alreadyAvailable: skipped
        ..sort((first, second) => first.line.compareTo(second.line)),
      catalogueBookCount: catalogueBooks,
    );
  }

  int get copyCount => books.fold(0, (sum, book) => sum + book.copies.length);

  /// [issues] grouped by problem, most rows first.
  List<BookImportProblemGroup> get problemGroups {
    final groups = <String, BookImportProblemGroup>{};
    for (final issue in issues) {
      for (final error in issue.errors) {
        groups
            .putIfAbsent(
              error.problem,
              () => BookImportProblemGroup(
                error.problem,
                error.fix,
                error.column,
                error.options,
              ),
            )
            .rows
            .add((
              line: issue.line,
              title: issue.title,
              value: error.value,
              note: error.note,
              suggestion: error.suggestion,
              firstCopyLine: error.firstCopyLine,
            ));
      }
    }
    return groups.values.toList()..sort(
      (first, second) => second.rows.length.compareTo(first.rows.length),
    );
  }

  /// [problemGroups] as sheet rows (header first), for the user to work through in Excel.
  List<List<String>> problemRows() => [
    ['Row', 'Title', 'Column', 'Problem', 'Value in your sheet', 'How to fix'],
    for (final issue in issues)
      for (final error in issue.errors)
        [
          '${issue.line}',
          issue.title,
          _header(error.column),
          error.problem,
          [?error.value, if (error.note case final note?) '($note)'].join(' '),
          error.fix,
        ],
  ];
}

/// The lists a sheet refers to by name. Every copy goes into [libraryId], chosen before the upload, and
/// only that library's categories count.
class BookImportLookups {
  const BookImportLookups({
    required this.libraryId,
    required this.categoryIds,
    required this.classIds,
    this.categoryOptions = const [],
    this.classOptions = const [],
  });

  final String libraryId;

  /// Lower-case category name (or `parent > child`) of the library to ID; null when two categories
  /// share the name.
  final Map<String, String?> categoryIds;
  final Map<String, int> classIds;

  /// The library's active categories (ID, `Parent > Child` name), offered for unknown names.
  final List<BookImportOption> categoryOptions;

  /// ERP classes (ID as text, name), offered for unknown class names.
  final List<BookImportOption> classOptions;
}

List<String> _list(String value) => [
  for (final part in value.split(';'))
    if (part.trim().isNotEmpty) part.trim(),
];

/// What schools type for "nothing": NA, N.A, N/A or dashes, also mixed as -NA-.
final _emptyMarker = RegExp(
  r'^[-_–—]*(n[./]?a\.?)?[-_–—]*$',
  caseSensitive: false,
);

/// A cell's text, with [_emptyMarker] read as empty.
String _cell(String value) {
  final text = value.trim();
  return _emptyMarker.hasMatch(text) ? '' : text;
}

/// `yyyy-MM-dd` of a date typed as `31/03/2024`, `31-03-2024`, `2024-03-31` or an Excel day
/// number; null when it is none of those or not a real day.
String? parseImportDate(String text) {
  DateTime? date;
  final dayFirst = RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})$')
      .firstMatch(text);
  final yearFirst = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(text);
  int part(RegExpMatch match, int group) => int.parse(match.group(group)!);
  if (dayFirst != null) {
    date = DateTime.utc(
      part(dayFirst, 3),
      part(dayFirst, 2),
      part(dayFirst, 1),
    );
    if (date.day != part(dayFirst, 1)) return null;
  } else if (yearFirst != null) {
    date = DateTime.utc(
      part(yearFirst, 1),
      part(yearFirst, 2),
      part(yearFirst, 3),
    );
    if (date.day != part(yearFirst, 3)) return null;
  } else if (RegExp(r'^\d{5}$').hasMatch(text)) {
    date = DateTime.utc(1899, 12, 30).add(Duration(days: int.parse(text)));
  }
  return date?.toApiDate();
}

/// Reads [rows] (header first), one copy per row, and groups them into books. Columns are taken
/// by their template name, a known other name or the user's [choices]; condition, category and
/// class values the import does not know are taken as the option the user chose (or the one
/// suggested) and listed in [BookImportPlan.values]. Rows are checked in slices with breaks from
/// [pacer], so a long sheet does not freeze the screen. Throws [FormatException] when the file
/// is empty or too long.
Future<BookImportPlan> planBookImport(
  List<List<String>> rows,
  BookImportLookups lookups, {
  BookImportChoices choices = const BookImportChoices(),
  ImportPacer? pacer,
}) async {
  final slices = pacer ?? ImportPacer();
  if (rows.isEmpty) throw const FormatException('The file is empty');
  final templateHeaders = {
    for (final column in bookImportColumns) column.key: column.header,
  };
  final columns = <BookImportColumnMatch>[];
  for (var index = 0; index < rows.first.length; index++) {
    final header = rows.first[index].trim();
    if (header.isEmpty) continue;
    final guess = guessColumn(header, templateHeaders);
    final chosen = choices.columns[importKey(header)];
    final key = chosen ?? guess?.key;
    columns.add(
      BookImportColumnMatch(
        index: index,
        header: header,
        key: key == null || key.isEmpty ? null : key,
        isExact: chosen == null && (guess?.exact ?? false),
        isChosen: chosen != null,
      ),
    );
  }
  final indexes = <String, int>{};
  final columnProblems = <String>[];
  for (final column in bookImportColumns) {
    final taken = [
      for (final match in columns)
        if (match.key == column.key) match,
    ];
    if (taken.length > 1) {
      columnProblems.add(
        '${taken.map((match) => '"${match.header}"').join(' and ')} are both taken as ${column.header}; choose one',
      );
    } else if (taken.isNotEmpty) {
      indexes[column.key] = taken.single.index;
    } else if (column.required) {
      columnProblems.add('Choose which column holds ${column.header}');
    }
  }
  final dataRows = [
    for (var index = 1; index < rows.length; index++)
      if (rows[index].any((cell) => cell.trim().isNotEmpty)) index,
  ];
  if (dataRows.length > bookImportMaxRows) {
    throw const FormatException(
      'Import at most $bookImportMaxRows copies at a time',
    );
  }
  if (columnProblems.isNotEmpty) {
    return BookImportPlan(
      const [],
      const [],
      columns: columns,
      columnProblems: columnProblems,
    );
  }

  final values = <String, BookImportValueMatch>{};

  /// The option [text] in [column] stands for, recording it in [values] for the preview: `''`
  /// for "leave empty", null while the user has not chosen one.
  String? match(
    String column,
    String text,
    List<BookImportOption> options,
    int line, {
    required bool canLeaveEmpty,
  }) {
    final key = valueChoiceKey(column, text);
    final entry = values.putIfAbsent(key, () {
      final chosen = choices.values[key];
      final suggestion = chosen == null
          ? suggestOption(column, text, options)
          : null;
      return BookImportValueMatch(
        column: column,
        sheetValue: text,
        options: options,
        canLeaveEmpty: canLeaveEmpty,
        chosen: chosen ?? suggestion,
        isSuggested: suggestion != null,
      );
    });
    entry.lines.add(line);
    return entry.chosen;
  }

  final books = <String, BookImportBook>{};
  final barcodeLines = <String, int>{};
  final accessionLines = <String, int>{};
  final issues = <BookImportIssue>[];
  final unknownAuthorLines = <int>[];
  final categoryNames = [
    for (final option in lookups.categoryOptions) option.label,
  ];
  for (final index in dataRows) {
    if (slices.isDue) await slices.pause();
    String value(String key) {
      final typed = choices.cells[cellChoiceKey(index + 1, key)];
      if (typed != null) return _cell(typed);
      final column = indexes[key];
      return column == null || column >= rows[index].length
          ? ''
          : _cell(rows[index][column]);
    }

    final errors = <BookImportError>[];
    var isUnmatched = false;
    final line = index + 1;
    final title = value('title');
    if (title.isEmpty) {
      errors.add(
        const BookImportError(
          problem: 'Title is empty',
          fix: 'Type the book\'s title.',
          column: 'title',
        ),
      );
    } else if (title.length > 200) {
      errors.add(
        BookImportError(
          problem: 'Title is longer than 200 characters',
          fix: 'Shorten the title to 200 characters or fewer.',
          column: 'title',
          value: title,
          suggestion: title.substring(0, 200).trim(),
        ),
      );
    }
    var authors = _list(value('authors'));
    final hasNoAuthor = authors.isEmpty;
    if (hasNoAuthor) {
      authors = const [unknownAuthor];
    } else if (authors.length > 10) {
      errors.add(
        BookImportError(
          problem: 'More than 10 authors',
          fix: 'A book can have up to 10 authors. Keep the first 10.',
          column: 'authors',
          value: value('authors'),
          suggestion: authors.take(10).join('; '),
        ),
      );
    }

    int? whole(String key, int min, int max) {
      final text = value(key);
      if (text.isEmpty) return null;
      final parsed = int.tryParse(text);
      if (parsed == null || parsed < min || parsed > max) {
        errors.add(
          BookImportError(
            problem: '${_header(key)} is not a valid number',
            fix: 'Type a whole number from $min to $max, or leave it empty.',
            column: key,
            value: text,
          ),
        );
        return null;
      }
      return parsed;
    }

    final year = whole('year', 1000, 2999);
    final pages = whole('pages', 1, 100000);
    final ddc = value('ddc');
    if (ddc.isNotEmpty && !isValidDdc(ddc)) {
      errors.add(
        BookImportError(
          problem: 'DDC number is not valid',
          fix: 'Enter a Dewey number such as 823.914, or leave it empty.',
          column: 'ddc',
          value: ddc,
        ),
      );
    }

    final classIds = <int>{};
    for (final name in _list(value('classes'))) {
      var id = lookups.classIds[name.toLowerCase()];
      if (id == null) {
        final chosen = match(
          'classes',
          name,
          lookups.classOptions,
          line,
          canLeaveEmpty: true,
        );
        if (chosen == null) isUnmatched = true;
        id = int.tryParse(chosen ?? '');
      }
      if (id != null) classIds.add(id);
    }

    // Without a barcode the accession number is the barcode.
    final accessionNumber = value('accessionNumber');
    final barcodeColumn = value('barcode').isEmpty
        ? 'accessionNumber'
        : 'barcode';
    final barcode = value('barcode').isEmpty
        ? accessionNumber
        : value('barcode');
    final earlierAccession = accessionLines[accessionNumber.toLowerCase()];
    if (accessionNumber.isEmpty) {
      // Optional.
    } else if (accessionNumber.length > 64) {
      errors.add(
        BookImportError(
          problem: 'Accession number is longer than 64 characters',
          fix: 'Use up to 64 characters, or leave it empty.',
          column: 'accessionNumber',
          value: accessionNumber,
        ),
      );
    } else if (earlierAccession != null) {
      errors.add(
        BookImportError(
          problem: 'Same accession number on two rows',
          fix: 'Every copy needs its own accession number.',
          column: 'accessionNumber',
          value: accessionNumber,
          note: 'also on row $earlierAccession',
        ),
      );
    }
    if (barcode.isEmpty) {
      // Optional: the system issues a code on import.
    } else if (barcode.length > 64 || barcode.contains('/')) {
      errors.add(
        BookImportError(
          problem: 'Barcode is too long or contains /',
          fix: 'Use up to 64 characters without /, or leave it empty and the system gives one.',
          column: barcodeColumn,
          value: barcode,
        ),
      );
    } else if (RegExp(r'^LB\d{6,}$', caseSensitive: false).hasMatch(barcode)) {
      errors.add(
        BookImportError(
          problem: 'Barcode looks like a system code (LB followed by numbers)',
          fix: 'Use your own code, or leave it empty and the system gives one.',
          column: barcodeColumn,
          value: barcode,
        ),
      );
    } else {
      final earlier = barcodeLines[barcode.toLowerCase()];
      if (earlier != null) {
        errors.add(
          BookImportError(
            problem: 'Same barcode on two rows',
            fix: 'Every copy needs its own barcode. Type a new one, or leave it empty and the system gives one.',
            column: barcodeColumn,
            value: barcode,
            note: 'also on row $earlier',
          ),
        );
      }
    }

    final categoryText = value('category');
    final categoryName = categoryText.toLowerCase().replaceAll(
      RegExp(r'\s*>\s*'),
      ' > ',
    );
    String? categoryId;
    if (categoryName.isEmpty) {
      errors.add(
        BookImportError(
          problem: 'Category is empty',
          fix: 'Choose the book\'s category.',
          column: 'category',
          options: categoryNames,
        ),
      );
    } else {
      // A name not in the library, or one used under two parents, is the user's choice.
      categoryId =
          lookups.categoryIds[categoryName] ??
          match(
            'category',
            categoryText,
            lookups.categoryOptions,
            line,
            canLeaveEmpty: false,
          );
      if (categoryId == null) isUnmatched = true;
    }

    final conditionText = value('condition');
    final condition = conditionText.isEmpty
        ? 'good'
        : const ['good', 'fair', 'poor'].contains(conditionText.toLowerCase())
        ? conditionText.toLowerCase()
        : match(
            'condition',
            conditionText,
            conditionOptions,
            line,
            canLeaveEmpty: false,
          );
    if (condition == null) isUnmatched = true;
    final priceText = value('price').replaceAll(
      RegExp(r'₹|\brs\b\.?|\binr\b|[,\s]', caseSensitive: false),
      '',
    );
    final price = priceText.isEmpty ? 0.0 : double.tryParse(priceText);
    if (price == null || price < 0 || price > 10000000) {
      errors.add(
        BookImportError(
          problem: 'Price is not an amount in rupees',
          fix: 'Type the price in rupees as a number, such as 250, or leave it empty. Convert other currencies (\$) to rupees.',
          column: 'price',
          value: value('price'),
        ),
      );
    }
    final dateText = value('acquiredDate');
    final date = dateText.isEmpty ? null : parseImportDate(dateText);
    if (dateText.isNotEmpty && date == null) {
      errors.add(
        BookImportError(
          problem: 'Purchase Date is not a date',
          fix: 'Type the date as 31/03/2024, or leave it empty for today.',
          column: 'acquiredDate',
          value: dateText,
        ),
      );
    }

    final identity = [
      title,
      authors.first,
      value('edition'),
      value('publisher'),
      '${year ?? ''}',
    ].map(importKey).join('|');
    final existing = books[identity];
    if (existing != null &&
        categoryId != null &&
        existing.categoryId != categoryId) {
      errors.add(
        BookImportError(
          problem: 'Copies of the same book have different categories',
          fix: 'All copies of a book need the same category. Pick the right one for each book.',
          column: 'category',
          value: value('category'),
          note: 'row ${existing.firstLine} has "${existing.categoryLabel}"',
          suggestion: existing.categoryLabel,
          options: categoryNames,
          firstCopyLine: existing.firstLine,
        ),
      );
    }

    if (errors.isNotEmpty) {
      issues.add(BookImportIssue(line, title, errors));
      continue;
    }
    // Waits for the user's choice in the preview; the plan is made again once they choose.
    if (isUnmatched) continue;
    if (hasNoAuthor) unknownAuthorLines.add(line);
    if (barcode.isNotEmpty) barcodeLines[barcode.toLowerCase()] = line;
    if (accessionNumber.isNotEmpty) {
      accessionLines[accessionNumber.toLowerCase()] = line;
    }
    String? orNull(String key) => value(key).isEmpty ? null : value(key);
    final group = books.putIfAbsent(
      identity,
      () => BookImportBook(
        identity: identity,
        firstLine: line,
        title: title,
        categoryId: categoryId!,
        categoryLabel:
            lookups.categoryOptions
                .where((option) => option.value == categoryId)
                .firstOrNull
                ?.label ??
            categoryText,
        book: {
          'title': title,
          'subtitle': orNull('subtitle'),
          'authors': authors,
          'publisher': orNull('publisher'),
          'edition': orNull('edition'),
          'year': year,
          'language': orNull('language'),
          'categoryId': categoryId,
          'classIds': classIds.toList(),
          'description': null,
          'pages': pages,
          'ddc': orNull('ddc'),
          'shelf': null,
          'keywords': _list(value('keywords')),
        },
      ),
    );
    group.copies.add(
      BookImportCopy(
        line: line,
        barcode: barcode.isEmpty ? null : barcode,
        accessionNumber: accessionNumber.isEmpty ? null : accessionNumber,
        libraryId: lookups.libraryId,
        shelf: orNull('shelf'),
        condition: condition!,
        price: price!,
        date: date,
      ),
    );
  }
  final bookList = books.values.toList();
  return BookImportPlan(
    bookList,
    issues,
    columns: columns,
    values: values.values.toList(),
    unknownAuthorLines: unknownAuthorLines,
    duplicates: await findLikelyDuplicates(bookList, choices.keptApart, slices),
  );
}

/// The template's name for column [key], as the user sees it.
String bookImportHeader(String key) => _header(key);

String _header(String key) =>
    bookImportColumns.firstWhere((column) => column.key == key).header;

/// The empty import sheet: a header and example rows (the first two are copies of one book).
List<List<String>> bookImportTemplateRows() {
  const columns = bookImportColumns;
  return [
    [
      for (final column in columns)
        column.required ? '${column.header} *' : column.header,
    ],
    [for (final column in columns) column.example],
    [
      for (final column in columns)
        switch (column.key) {
          'barcode' => 'BC-0002',
          'accessionNumber' => 'ACC-0002',
          _ => column.example,
        },
    ],
    [
      for (final column in columns)
        switch (column.key) {
          'barcode' => 'BC-0003',
          'accessionNumber' => 'ACC-0003',
          'title' => 'Malgudi Days',
          'authors' => 'R. K. Narayan',
          'category' => 'Fiction',
          'condition' => 'fair',
          'price' => '180',
          'subtitle' => '',
          'publisher' => 'Indian Thought',
          'edition' => '',
          'year' => '1982',
          'pages' => '240',
          'classes' => 'Class 6',
          'keywords' => 'stories',
          _ => column.example,
        },
    ],
  ];
}

/// What each column takes, for the Instructions sheet.
List<List<String>> bookImportInstructionRows() => [
  ['Column', 'Required', 'What to enter'],
  for (final column in bookImportColumns)
    [column.header, column.required ? 'Yes' : 'No', column.help],
  [],
  ['Notes'],
  [
    'One row per physical copy. Delete the example rows and keep the header row.',
  ],
  [
    'Your own sheet works too: the import page asks which column is which, and which Condition, Category or Class each of your own values means.',
  ],
  [
    'Every copy goes into the library you choose on the import page, so there is no Library column. Category must be one of that library\'s categories.',
  ],
  [
    'Rows with the same Title, first Author, Edition, Publisher and Year are one book; its copies are grouped under it.',
  ],
  [
    'Importing a file again adds only what the library does not have yet: a row whose barcode is already a copy of that book is skipped, and a book already in the catalogue gets only the rows without a barcode beyond the copies it already has. A barcode used by another book is refused.',
  ],
  [
    'The book details (Category, Subtitle, Classes, ...) come from the first row of each book.',
  ],
  ['Import at most $bookImportMaxRows copies per file.'],
];

String bookImportTemplateCsv() {
  final rows = bookImportTemplateRows();
  return toCsv(rows.first, rows.skip(1).toList());
}

List<int> bookImportTemplateXlsx() => buildXlsx({
  'Copies': bookImportTemplateRows(),
  'Instructions': bookImportInstructionRows(),
});
