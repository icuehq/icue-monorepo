import 'package:school_library/src/import/book_import.dart';
import 'package:school_library/src/import/import_pacer.dart';
import 'package:school_library/src/services/title_identity.dart';

/// Books of one import that look like the same book typed differently (`LET'S MEASURE THINGS`
/// and `LETS MEASURE THINGS`), most copies first. The user merges them or keeps them apart.
class BookImportDuplicate {
  BookImportDuplicate(this.books)
    : key = ([for (final book in books) book.identity]..sort()).join('||');

  /// Names the group for a keep-apart decision.
  final String key;
  final List<BookImportBook> books;

  int get copyCount => books.fold(0, (sum, book) => sum + book.copies.length);
}

/// Letters and digits only, lower case: punctuation and spaces are the commonest typing slips.
String _compact(Object? value) => '${value ?? ''}'.toLowerCase().replaceAll(
  RegExp(r'[^\p{L}\p{N}]', unicode: true),
  '',
);

/// Words that tell volumes or parts apart: numbers and single letters (`Book 21`, `Part A`).
String _volumeMarkers(String title) => ([
  // `Let's` is one word, not `Let` and a part `s`.
  for (final word in importKey(
    title.replaceAll(RegExp('[\'\u2019`]'), ''),
  ).split(' '))
    if (word.length == 1 || RegExp(r'^\d+$').hasMatch(word)) word,
]..sort()).join(' ');

/// Typing slips allowed in a title of [length] letters: none in short titles, where one letter
/// often makes another book (`Snowy`, `Snow`).
int _slips(int length) => length < 8
    ? 0
    : length < 16
    ? 1
    : 2;

/// Edit distance between [first] and [second], or `limit + 1` once it is above [limit].
int _distance(String first, String second, int limit) {
  if ((first.length - second.length).abs() > limit) return limit + 1;
  if (first == second) return 0;
  var previous = List<int>.generate(second.length + 1, (index) => index);
  for (var row = 1; row <= first.length; row++) {
    final current = List<int>.filled(second.length + 1, 0)..[0] = row;
    var best = row;
    for (var column = 1; column <= second.length; column++) {
      final cost = first.codeUnitAt(row - 1) == second.codeUnitAt(column - 1)
          ? 0
          : 1;
      final value = [
        previous[column] + 1,
        current[column - 1] + 1,
        previous[column - 1] + cost,
      ].reduce((low, next) => next < low ? next : low);
      current[column] = value;
      if (value < best) best = value;
    }
    if (best > limit) return limit + 1;
    previous = current;
  }
  return previous[second.length];
}

/// Groups of [books] whose titles differ only by punctuation, spacing or a typing slip, and
/// whose author, edition, publisher and year match or nearly match. Groups in [keptApart] (by
/// [BookImportDuplicate.key]) are left out, as are groups whose every copy has its own number
/// (barcode or accession number): those rows are taken as the sheet has them. Only books sharing the first or last four letters of
/// the title are compared, which catches nearly every slip without comparing every pair.
Future<List<BookImportDuplicate>> findLikelyDuplicates(
  List<BookImportBook> books,
  Set<String> keptApart,
  ImportPacer pacer,
) async {
  final titles = [for (final book in books) _compact(book.title)];
  final markers = [for (final book in books) _volumeMarkers(book.title)];
  final details = [
    for (final book in books)
      [
        (book.book['authors']! as List).first,
        book.book['edition'],
        book.book['publisher'],
        book.book['year'],
      ].map(_compact).join('|'),
  ];
  final buckets = <String, List<int>>{};
  for (var index = 0; index < books.length; index++) {
    final title = titles[index];
    if (title.isEmpty) continue;
    final end = title.length < 4 ? title.length : 4;
    buckets.putIfAbsent('<${title.substring(0, end)}', () => []).add(index);
    buckets
        .putIfAbsent('>${title.substring(title.length - end)}', () => [])
        .add(index);
  }

  // Union-find over book positions.
  final parent = List<int>.generate(books.length, (index) => index);
  int root(int index) {
    var node = index;
    while (parent[node] != node) {
      parent[node] = parent[parent[node]];
      node = parent[node];
    }
    return node;
  }

  for (final bucket in buckets.values) {
    for (var first = 0; first < bucket.length; first++) {
      if (pacer.isDue) await pacer.pause();
      for (var second = first + 1; second < bucket.length; second++) {
        final one = bucket[first];
        final other = bucket[second];
        if (root(one) == root(other)) continue;
        // Another volume or part, not a typing slip.
        if (markers[one] != markers[other]) continue;
        final titleOne = titles[one];
        final titleOther = titles[other];
        final shorter = titleOne.length < titleOther.length
            ? titleOne.length
            : titleOther.length;
        final slips = _slips(shorter);
        if (_distance(titleOne, titleOther, slips) > slips) continue;
        final detailOne = details[one];
        final detailOther = details[other];
        final detailSlips = detailOne.length ~/ 10 < 2
            ? 2
            : detailOne.length ~/ 10;
        if (_distance(detailOne, detailOther, detailSlips) > detailSlips) {
          continue;
        }
        parent[root(one)] = root(other);
      }
    }
  }

  final groups = <int, List<BookImportBook>>{};
  for (var index = 0; index < books.length; index++) {
    groups.putIfAbsent(root(index), () => []).add(books[index]);
  }
  return [
    for (final group in groups.values)
      if (group.length > 1 &&
          group.any((book) => book.copies.any((copy) => copy.barcode == null)))
        BookImportDuplicate(
          group..sort(
            (first, second) => second.copies.length != first.copies.length
                ? second.copies.length.compareTo(first.copies.length)
                : first.firstLine.compareTo(second.firstLine),
          ),
        ),
  ].where((duplicate) => !keptApart.contains(duplicate.key)).toList()..sort(
    (first, second) =>
        first.books.first.firstLine.compareTo(second.books.first.firstLine),
  );
}

/// The cells that make every copy of the other [books] a copy of [keep]: its title, first
/// author, edition, publisher and year.
List<(int, String, String)> mergeCells(
  Iterable<BookImportBook> books,
  BookImportBook keep,
) {
  final book = keep.book;
  final values = {
    'title': keep.title,
    'authors': (book['authors']! as List).join('; '),
    'edition': '${book['edition'] ?? ''}',
    'publisher': '${book['publisher'] ?? ''}',
    'year': '${book['year'] ?? ''}',
  };
  return [
    for (final other in books)
      if (!identical(other, keep))
        for (final copy in other.copies)
          for (final MapEntry(key: column, value: value) in values.entries)
            (copy.line, column, value),
  ];
}
