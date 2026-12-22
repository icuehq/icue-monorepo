import 'package:flutter_test/flutter_test.dart';
import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/import/book_import_matching.dart';
import 'package:school_library/src/models/library_copies.dart';

const _lookups = BookImportLookups(
  libraryId: 'library-1',
  categoryIds: {'biography': 'category-1', 'fiction': 'category-2'},
  classIds: {'class 8': 8},
  categoryOptions: [
    BookImportOption('category-1', 'Biography'),
    BookImportOption('category-2', 'Fiction'),
  ],
  classOptions: [BookImportOption('8', 'Class 8')],
);

/// A school's own sheet: other header names and an extra column.
List<List<String>> _sheet(List<List<String>> rows) => [
  ['Branch Name', 'Title', 'Author', 'Publishers', 'Category', 'Condition'],
  ...rows,
];

void main() {
  group('columns', () {
    test('takes known other names and leaves unknown columns out', () async {
      final plan = await planBookImport(
        _sheet([
          [
            'Madhapur',
            'Wings of Fire',
            'Kalam',
            'Universities',
            'Biography',
            'good',
          ],
        ]),
        _lookups,
      );
      final byHeader = {
        for (final column in plan.columns) column.header: column,
      };
      expect(byHeader['Title']!.isExact, isTrue);
      expect(byHeader['Author']!.key, 'authors');
      expect(byHeader['Author']!.isExact, isFalse);
      expect(byHeader['Publishers']!.key, 'publisher');
      expect(byHeader['Branch Name']!.key, isNull);
      expect(plan.isReady, isTrue);
      expect(plan.books.single.book['publisher'], 'Universities');
    });

    test('waits for a required column, then uses the chosen one', () async {
      final rows = [
        ['Book', 'Author', 'Category'],
        ['Wings of Fire', 'Kalam', 'Biography'],
      ];
      final waiting = await planBookImport(rows, _lookups);
      expect(waiting.columnProblems, ['Choose which column holds Title']);
      expect(waiting.books, isEmpty);

      final chosen = await planBookImport(
        rows,
        _lookups,
        choices: const BookImportChoices().withColumn('Book', 'title'),
      );
      expect(chosen.isReady, isTrue);
      expect(chosen.books.single.title, 'Wings of Fire');
    });

    test('reports two columns taken as the same one', () async {
      final plan = await planBookImport([
        ['Title', 'Author', 'Authors', 'Category'],
        ['Wings of Fire', 'Kalam', 'Kalam', 'Biography'],
      ], _lookups);
      expect(plan.columnProblems.single, contains('both taken as Authors'));
    });
  });

  test('numbering continues from the highest plain accession number', () {
    expect(highestAccession(['0001', '5684', 'ACC-9999', '2024/001']), 5684);
    expect(highestAccession(['ACC-1']), 0);
  });

  test('a plain-number barcode is the accession number when none is given', () {
    expect(accessionsFor(['5690', 'BC-1'], null), ['5690', '']);
    expect(accessionsFor(['5690', 'BC-1'], ['12', 'A-2']), ['12', 'A-2']);
    expect(accessionsFor(['9780140461190'], null), isNull);
    expect(accessionsFor(null, ['7']), ['7']);
  });

  group('values', () {
    test('reads NA and dashes as empty', () async {
      final plan = await planBookImport(
        _sheet([
          ['', 'Wings of Fire', 'NA', '-NA-', 'Biography', '-'],
          ['', 'N.A', 'Na Kim', '', 'Biography', 'good'],
        ]),
        _lookups,
      );
      final book = plan.books.single;
      expect(plan.unknownAuthorLines, [2]);
      expect(book.book['publisher'], isNull);
      expect(book.copies.single.condition, 'good');
      expect(plan.issues.single.line, 3);
      expect(plan.issues.single.errors.single.column, 'title');
    });

    test('suggests a condition for a known word', () async {
      final plan = await planBookImport(
        _sheet([
          ['', 'Wings of Fire', 'Kalam', '', 'Biography', 'ok'],
          ['', 'Wings of Fire', 'Kalam', '', 'Biography', 'Not Good'],
        ]),
        _lookups,
      );
      expect(plan.isReady, isTrue);
      expect([for (final match in plan.values) match.chosen], ['fair', 'poor']);
      expect(plan.values.every((match) => match.isSuggested), isTrue);
      expect(
        [for (final copy in plan.books.single.copies) copy.condition],
        ['fair', 'poor'],
      );
    });

    test('holds rows with an unknown value until the user chooses', () async {
      final rows = _sheet([
        ['', 'Wings of Fire', 'Kalam', '', 'Biography', 'scratched'],
        ['', 'Malgudi Days', 'Narayan', '', 'Fiction', 'good'],
        ['', 'Wings of Fire', 'Kalam', '', 'Biography', 'Scratched'],
      ]);
      final waiting = await planBookImport(rows, _lookups);
      expect(waiting.isReady, isFalse);
      expect(waiting.unmatchedCount, 1);
      expect(waiting.values.single.lines, [2, 4]);
      expect([for (final book in waiting.books) book.title], ['Malgudi Days']);

      final chosen = await planBookImport(
        rows,
        _lookups,
        choices: const BookImportChoices().withValue(
          'condition',
          'scratched',
          'poor',
        ),
      );
      expect(chosen.isReady, isTrue);
      expect(chosen.values.single.isSuggested, isFalse);
      final wings = chosen.books.firstWhere(
        (book) => book.title == 'Wings of Fire',
      );
      expect(wings.copies.map((copy) => copy.condition), ['poor', 'poor']);
    });

    test('matches an unknown category to the chosen one', () async {
      final rows = _sheet([
        ['', 'Wings of Fire', 'Kalam', '', 'Life Stories', 'good'],
      ]);
      expect((await planBookImport(rows, _lookups)).unmatchedCount, 1);
      final plan = await planBookImport(
        rows,
        _lookups,
        choices: const BookImportChoices().withValue(
          'category',
          'Life Stories',
          'category-1',
        ),
      );
      expect(plan.books.single.categoryId, 'category-1');
    });

    test(
      'suggests a category only when the names match after dropping a plural s',
      () async {
        final plan = await planBookImport(
          _sheet([
            ['', 'Wings of Fire', 'Kalam', '', 'Biographies', 'good'],
          ]),
          _lookups,
        );
        expect(plan.values.single.chosen, isNull);
        final singular = await planBookImport(
          _sheet([
            ['', 'Wings of Fire', 'Kalam', '', 'Fictions', 'good'],
          ]),
          _lookups,
        );
        expect(singular.values.single.chosen, 'category-2');
        expect(singular.isReady, isTrue);
      },
    );

    test('drops an unknown class when the user leaves it empty', () async {
      final rows = [
        ['Title', 'Authors', 'Category', 'Classes'],
        ['Wings of Fire', 'Kalam', 'Biography', 'VIII; Class 8'],
      ];
      final waiting = await planBookImport(rows, _lookups);
      expect(waiting.values.single.sheetValue, 'VIII');
      expect(waiting.values.single.canLeaveEmpty, isTrue);
      final plan = await planBookImport(
        rows,
        _lookups,
        choices: const BookImportChoices().withValue('classes', 'VIII', ''),
      );
      expect(plan.books.single.book['classIds'], [8]);
    });
  });

  test('groups copies of one book however far apart they are', () async {
    final plan = await planBookImport(
      _sheet([
        ['', 'Wings of Fire', 'Kalam', 'Universities', 'Biography', 'good'],
        for (var index = 0; index < 150; index++)
          ['', 'Book $index', 'Author', '', 'Fiction', 'good'],
        ['', 'wings of fire', 'KALAM', 'Universities', 'Biography', 'good'],
      ]),
      _lookups,
    );
    final wings = plan.books.firstWhere(
      (book) => book.title == 'Wings of Fire',
    );
    expect(wings.copies.map((copy) => copy.line), [2, 153]);
  });

  group('accession numbers and DDC', () {
    Future<BookImportPlan> plan(List<List<String>> rows) => planBookImport([
      ['Title', 'Author', 'Category', 'Barcode', 'Accession number', 'DDC'],
      ...rows,
    ], _lookups);
    List<String> problems(BookImportPlan plan) => [
      for (final issue in plan.issues)
        for (final error in issue.errors)
          '${issue.line} ${error.column} ${error.problem}',
    ];

    test(
      'the accession number is the barcode when the sheet has none',
      () async {
        final result = await plan([
          ['Godan', 'Premchand', 'Fiction', '', 'ACC-1', '891.433'],
          ['Godan', 'Premchand', 'Fiction', 'BC-2', 'ACC-2', ''],
          ['Godan', 'Premchand', 'Fiction', '', '', ''],
        ]);
        expect(result.isReady, isTrue);
        final copies = result.books.single.copies;
        expect(
          [for (final copy in copies) copy.barcode],
          ['ACC-1', 'BC-2', null],
        );
        expect(
          [for (final copy in copies) copy.accessionNumber],
          ['ACC-1', 'ACC-2', null],
        );
        expect(result.books.single.book['ddc'], '891.433');
        // What the preview shows for the book.
        expect(result.books.single.ddc, '891.433');
        expect(result.books.single.accessionLabel, 'ACC-1 … ACC-2');
      },
    );

    test('copies with and without a code go in separate batches, each with its accession numbers', () async {
      final result = await plan([
        ['Godan', 'Premchand', 'Fiction', '', 'ACC-1', ''],
        ['Godan', 'Premchand', 'Fiction', '', '', ''],
      ]);
      final batches = result.books.single.copyBatches;
      expect(batches.length, 2);
      expect(batches.first['barcodes'], ['ACC-1']);
      expect(batches.first['accessionNumbers'], ['ACC-1']);
      expect(batches.last.containsKey('barcodes'), isFalse);
      expect(batches.last.containsKey('accessionNumbers'), isFalse);
    });

    test(
      'refuses a repeated accession number, a system-looking one and a bad DDC',
      () async {
        final result = await plan([
          ['Godan', 'Premchand', 'Fiction', 'B-1', 'ACC-1', ''],
          ['Godan', 'Premchand', 'Fiction', 'B-2', 'ACC-1', ''],
          ['Godan', 'Premchand', 'Fiction', '', 'LB000123', 'abc'],
        ]);
        expect(problems(result), [
          '3 accessionNumber Same accession number on two rows',
          '4 ddc DDC number is not valid',
          '4 accessionNumber Barcode looks like a system code (LB followed by numbers)',
        ]);
      },
    );
  });

  test('accepts rupee prices and refuses other currencies', () async {
    final plan = await planBookImport([
      ['Title', 'Authors', 'Category', 'Price'],
      ['Wings of Fire', 'Kalam', 'Biography', 'Rs. 1,250'],
      ['Malgudi Days', 'Narayan', 'Fiction', r'$3.99'],
    ], _lookups);
    expect(plan.books.single.copies.single.price, 1250);
    expect(plan.issues.single.line, 3);
    expect(plan.issues.single.errors.single.value, r'$3.99');
  });

  test('groups problems so each is explained once', () async {
    final plan = await planBookImport([
      ['Title', 'Authors', 'Category', 'Price'],
      ['', 'Kalam', 'Biography', ''],
      ['', 'Narayan', 'Fiction', r'$2'],
      ['', 'Narayan', 'Fiction', ''],
    ], _lookups);
    final groups = plan.problemGroups;
    expect(
      [for (final group in groups) group.problem],
      ['Title is empty', 'Price is not an amount in rupees'],
    );
    expect([for (final row in groups.first.rows) row.line], [2, 3, 4]);
    expect(plan.problemRows(), hasLength(5));
    expect(plan.problemRows()[3], [
      '3',
      '',
      'Price',
      'Price is not an amount in rupees',
      r'$2',
      groups.last.fix,
    ]);
  });

  test(
    'saves rows with no author as Unknown and groups them by title',
    () async {
      final plan = await planBookImport([
        ['Title', 'Authors', 'Category', 'Publisher'],
        ['Panchatantra', '', 'Fiction', 'Ladybird'],
        ['Wings of Fire', 'Kalam', 'Biography', ''],
        ['Panchatantra', ' ', 'Fiction', 'Ladybird'],
      ], _lookups);
      expect(plan.isReady, isTrue);
      expect(plan.unknownAuthorLines, [2, 4]);
      final panchatantra = plan.books.firstWhere(
        (book) => book.title == 'Panchatantra',
      );
      expect(panchatantra.book['authors'], [unknownAuthor]);
      expect(panchatantra.copies, hasLength(2));
    },
  );

  group('fixing on the page', () {
    test('one category for a book fixes its first copy too', () async {
      final rows = _sheet([
        ['Madhapur', 'Wings of Fire', 'Kalam', 'U', 'Biography', 'good'],
        ['Madhapur', 'Wings of Fire', 'Kalam', 'U', 'Fiction', 'good'],
        ['Madhapur', 'Wings of Fire', 'Kalam', 'U', 'Fiction', 'good'],
      ]);
      final first = await planBookImport(rows, _lookups);
      final conflicts = first.problemGroups.single.byFirstCopy;
      expect(conflicts.keys, [2]);
      expect([for (final row in conflicts[2]!) row.line], [3, 4]);

      final fixed = await planBookImport(
        rows,
        _lookups,
        choices: const BookImportChoices().withCells([
          for (final line in [2, 3, 4]) (line, 'category', 'Fiction'),
        ]),
      );
      expect(fixed.issues, isEmpty);
      expect(fixed.books.single.categoryId, 'category-2');
      expect(fixed.books.single.copies, hasLength(3));
    });

    final rows = [
      ['Title', 'Authors', 'Category', 'Year'],
      ['Wings of Fire', 'Kalam', 'Biography', '1999'],
      ['Wings of Fire', 'Kalam', 'Fiction', '1999'],
      ['Malgudi Days', 'Narayan', 'Fiction', '62'],
    ];

    test('offers the first copy\'s category and accepts typed fixes', () async {
      final plan = await planBookImport(rows, _lookups);
      final category = plan.problemGroups.firstWhere(
        (group) => group.column == 'category',
      );
      expect(category.rows.single.line, 3);
      expect(category.rows.single.suggestion, 'Biography');
      expect(category.options, ['Biography', 'Fiction']);
      expect(category.canClear, isFalse);
      final year = plan.problemGroups.firstWhere(
        (group) => group.column == 'year',
      );
      expect(year.canClear, isTrue);
      expect(year.rows.single.value, '62');

      final fixed = await planBookImport(
        rows,
        _lookups,
        choices: const BookImportChoices().withCells([
          (3, 'category', 'Biography'),
          (4, 'year', ''),
        ]),
      );
      expect(fixed.isReady, isTrue);
      expect(fixed.books.first.copies, hasLength(2));
      expect(fixed.books.last.book['year'], isNull);
    });

    test('undo puts the sheet\'s values back', () async {
      final choices = const BookImportChoices().withCells([
        (4, 'year', '1962'),
      ]).withoutCells();
      expect(
        (await planBookImport(rows, _lookups, choices: choices)).issues,
        hasLength(2),
      );
    });
  });

  test('reserved system barcodes go, in order, only to copies without a sheet barcode', () {
    final batchesPerBook = [
      [
        {'quantity': 2},
        {
          'quantity': 1,
          'barcodes': ['ACC-1'],
        },
      ],
      [
        {'quantity': 3},
      ],
    ];
    expect(awaitingBarcodes(batchesPerBook), 5);
    final assigned = withReservedBarcodes(batchesPerBook, [
      'LB000011',
      'LB000012',
      'LB000013',
      'LB000014',
      'LB000015',
    ]);
    expect(assigned[0][0]['reservedBarcodes'], ['LB000011', 'LB000012']);
    expect(assigned[0][1], batchesPerBook[0][1]);
    expect(assigned[1][0]['reservedBarcodes'], [
      'LB000013',
      'LB000014',
      'LB000015',
    ]);
    expect(awaitingBarcodes([[]]), 0);
  });
}
