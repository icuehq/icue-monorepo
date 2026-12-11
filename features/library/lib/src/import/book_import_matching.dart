/// Matching a school's own spreadsheet to the import: which of its columns is which template
/// column, and which accepted value each of its own values (conditions, categories, classes)
/// stands for. The import page asks the user about everything it cannot match exactly.
library;

import 'package:school_library/src/services/title_identity.dart';

/// One accepted value of a matched column: what is stored ([value]) and what the user sees.
class BookImportOption {
  const BookImportOption(this.value, this.label);

  final String value;
  final String label;
}

/// The user's answers, kept while the same file is open.
class BookImportChoices {
  const BookImportChoices({
    this.columns = const {},
    this.values = const {},
    this.cells = const {},
    this.keptApart = const {},
  });

  /// Sheet header (as [importKey]) to the template column key it holds; `''` means the column
  /// is not imported.
  final Map<String, String> columns;

  /// `column|value` (see [valueChoiceKey]) to the chosen option value; `''` leaves it empty.
  final Map<String, String> values;

  /// Cells the user retyped on the import page (see [cellChoiceKey]), used instead of the sheet's.
  /// Merging look-alike books also writes here.
  final Map<String, String> cells;

  /// Look-alike books the user said are different books (`BookImportDuplicate.key`).
  final Set<String> keptApart;

  BookImportChoices _copy({
    Map<String, String>? columns,
    Map<String, String>? values,
    Map<String, String>? cells,
    Set<String>? keptApart,
  }) => BookImportChoices(
    columns: columns ?? this.columns,
    values: values ?? this.values,
    cells: cells ?? this.cells,
    keptApart: keptApart ?? this.keptApart,
  );

  BookImportChoices withCells(
    Iterable<(int line, String column, String value)> typed,
  ) => _copy(
    cells: {
      ...cells,
      for (final (line, column, value) in typed)
        cellChoiceKey(line, column): value,
    },
  );

  /// Puts back the sheet's own values (undoing typed fixes and merges) and asks again about
  /// look-alike books.
  BookImportChoices withoutCells() =>
      _copy(cells: const {}, keptApart: const {});

  BookImportChoices withKeptApart(Iterable<String> keys) =>
      _copy(keptApart: {...keptApart, ...keys});

  BookImportChoices withColumn(String header, String key) =>
      _copy(columns: {...columns, importKey(header): key});

  BookImportChoices withValue(
    String column,
    String sheetValue,
    String option,
  ) => _copy(values: {...values, valueChoiceKey(column, sheetValue): option});
}

/// What one sheet column is taken as.
class BookImportColumnMatch {
  const BookImportColumnMatch({
    required this.index,
    required this.header,
    required this.key,
    required this.isExact,
    required this.isChosen,
  });

  /// Zero-based position in the sheet.
  final int index;
  final String header;

  /// Template column key, or null when the column is not imported.
  final String? key;

  /// True when the header is the template's own name: nothing to show the user.
  final bool isExact;

  /// True when [key] is the user's choice rather than the import's guess.
  final bool isChosen;
}

/// A value in the sheet that is not one the import accepts, with the rows using it and the
/// option it stands for: chosen by the user, else suggested, else null (import waits).
class BookImportValueMatch {
  BookImportValueMatch({
    required this.column,
    required this.sheetValue,
    required this.options,
    required this.canLeaveEmpty,
    required this.chosen,
    required this.isSuggested,
  });

  /// Template column key (`condition`, `category` or `classes`).
  final String column;
  final String sheetValue;
  final List<BookImportOption> options;

  /// True for an optional column, whose value may be dropped.
  final bool canLeaveEmpty;

  /// Option value, `''` for "leave empty", or null while unanswered.
  final String? chosen;

  /// True when [chosen] is the import's guess rather than the user's answer.
  final bool isSuggested;
  final lines = <int>[];
}

String cellChoiceKey(int line, String column) => '$line|$column';

String valueChoiceKey(String column, String sheetValue) =>
    '$column|${importKey(sheetValue)}';

/// Other headers schools use for each template column, as [importKey]s.
const _columnAliases = <String, List<String>>{
  'barcode': [
    'accession',
    'accession no',
    'accession number',
    'acc no',
    'book no',
    'book number',
    'copy no',
  ],
  'title': ['book title', 'book name', 'name of the book', 'titles'],
  'authors': ['author', 'author name', 'authors name', 'writer', 'writers'],
  'category': ['categories', 'subject', 'genre'],
  'shelf': ['rack', 'rack no', 'shelf no', 'location'],
  'condition': ['status', 'book condition', 'copy condition'],
  'price': ['cost', 'amount', 'mrp', 'book price'],
  'acquiredDate': [
    'date',
    'purchased date',
    'date of purchase',
    'acquired date',
    'bill date',
  ],
  'publisher': ['publishers', 'publication', 'publications', 'publisher name'],
  'edition': ['editions'],
  'year': ['publication year', 'year of publication', 'published year'],
  'pages': ['no of pages', 'number of pages', 'page count', 'total pages'],
  'classes': ['class', 'grade', 'grades', 'standard', 'standards'],
  'keywords': ['keyword', 'tags', 'tag'],
};

/// Template column key a header names: its own name (`exact`) or a known other name.
({String key, bool exact})? guessColumn(
  String header,
  Map<String, String> templateHeaders,
) {
  final key = importKey(header);
  for (final MapEntry(key: column, value: name) in templateHeaders.entries) {
    if (importKey(name) == key) return (key: column, exact: true);
  }
  for (final MapEntry(key: column, value: aliases) in _columnAliases.entries) {
    if (aliases.contains(key)) return (key: column, exact: false);
  }
  return null;
}

/// Words schools use for each condition.
const _conditionWords = <String, List<String>>{
  'good': ['new', 'very good', 'excellent', 'fine', 'brand new', 'best'],
  'fair': ['ok', 'okay', 'average', 'used', 'normal', 'moderate', 'medium'],
  'poor': ['bad', 'not good', 'damaged', 'torn', 'worn', 'very bad', 'old'],
};

const conditionOptions = [
  BookImportOption('good', 'Good'),
  BookImportOption('fair', 'Fair'),
  BookImportOption('poor', 'Poor'),
];

/// [importKey] without plurals and the words that only label a class.
String _looseKey(String value) => importKey(value)
    .split(' ')
    .where(
      (word) => !const ['class', 'grade', 'std', 'standard'].contains(word),
    )
    .map(
      (word) => word.length > 3 && word.endsWith('s')
          ? word.substring(0, word.length - 1)
          : word,
    )
    .join(' ');

/// The option [sheetValue] most likely stands for, if one is clear.
String? suggestOption(
  String column,
  String sheetValue,
  List<BookImportOption> options,
) {
  final key = importKey(sheetValue);
  if (column == 'condition') {
    for (final MapEntry(key: condition, value: words)
        in _conditionWords.entries) {
      if (words.contains(key)) return condition;
    }
    return null;
  }
  final loose = _looseKey(sheetValue);
  if (loose.isEmpty) return null;
  final found = [
    for (final option in options)
      if (_looseKey(option.label) == loose ||
          _looseKey(option.label.split('>').last) == loose)
        option.value,
  ];
  return found.length == 1 ? found.single : null;
}
