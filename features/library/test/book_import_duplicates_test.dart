import 'package:flutter_test/flutter_test.dart';
import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/import/book_import_duplicates.dart';
import 'package:school_library/src/import/book_import_matching.dart';

const _lookups = BookImportLookups(
  libraryId: 'library-1',
  categoryIds: {'maths': 'category-1'},
  classIds: {},
  categoryOptions: [BookImportOption('category-1', 'Maths')],
);

List<List<String>> _sheet(List<String> titles) => [
  ['Title', 'Authors', 'Category', 'Publisher'],
  for (final title in titles) [title, 'Albert', 'Maths', 'ETL'],
];

Future<List<List<String>>> _groups(
  List<String> titles, {
  BookImportChoices choices = const BookImportChoices(),
}) async {
  final plan = await planBookImport(_sheet(titles), _lookups, choices: choices);
  return [
    for (final duplicate in plan.duplicates)
      [for (final book in duplicate.books) book.title],
  ];
}

void main() {
  test('finds titles differing by an apostrophe or a missing letter', () async {
    expect(
      await _groups([
        "LET'S MEASURE THINGS",
        "LET'S UT THINGS TOGETHER",
        'THINGS AROUND US',
        'LETS MEASURE THINGS',
        "LET'S PUT THINGS TOGETHER",
        'THINGS TO DO',
      ]),
      [
        ["LET'S MEASURE THINGS", 'LETS MEASURE THINGS'],
        ["LET'S UT THINGS TOGETHER", "LET'S PUT THINGS TOGETHER"],
      ],
    );
  });

  test('keeps volumes, parts and short titles apart', () async {
    expect(
      await _groups([
        'DEMON SLAYER - 11',
        'DEMON SLAYER - 14',
        'SEA OF STORIES PART A',
        'SEA OF STORIES PART C',
        'SNOWY',
        'SNOW',
      ]),
      isEmpty,
    );
  });

  test('does not group books by different authors', () async {
    final plan = await planBookImport([
      ['Title', 'Authors', 'Category'],
      ['Tiger Fry', 'Bikram K. Das', 'Maths'],
      ['Tiger Fryy', 'Gauri Dharmapal', 'Maths'],
    ], _lookups);
    expect(plan.duplicates, isEmpty);
  });

  test('merging makes one book with every copy', () async {
    final titles = ["LET'S MEASURE THINGS", 'LETS MEASURE THINGS'];
    final first = await planBookImport(_sheet(titles), _lookups);
    expect(first.isReady, isFalse);
    final duplicate = first.duplicates.single;
    final merged = await planBookImport(
      _sheet(titles),
      _lookups,
      choices: const BookImportChoices().withCells(
        mergeCells(duplicate, duplicate.books.first),
      ),
    );
    expect(merged.duplicates, isEmpty);
    expect(merged.books.single.title, "LET'S MEASURE THINGS");
    expect(merged.books.single.copies.map((copy) => copy.line), [2, 3]);
    expect(merged.isReady, isTrue);
  });

  test('a group kept apart is not asked about again', () async {
    final titles = ["LET'S MEASURE THINGS", 'LETS MEASURE THINGS'];
    final first = await planBookImport(_sheet(titles), _lookups);
    final apart = await planBookImport(
      _sheet(titles),
      _lookups,
      choices: const BookImportChoices().withKeptApart([
        first.duplicates.single.key,
      ]),
    );
    expect(apart.duplicates, isEmpty);
    expect(apart.books, hasLength(2));
    expect(apart.isReady, isTrue);
  });
}
