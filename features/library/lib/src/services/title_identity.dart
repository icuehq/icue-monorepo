/// Lower-case whole words of [value], one space apart; punctuation is dropped. Used wherever names
/// typed differently are compared (book identity, import headers and values).
String importKey(Object? value) => '${value ?? ''}'
    .toLowerCase()
    .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
    .where((word) => word.isNotEmpty)
    .join(' ');

/// Identity of a catalogue title: its title, first author, edition, publisher and year. Titles with
/// the same key are one book (`libraryCatalogue.identityKey`, `uniqueKeys`), for the book form and
/// the import alike.
String titleIdentityKey(Map<String, Object?> book) {
  final authors = book['authors']! as List<Object?>;
  final parts = [
    book['title'],
    authors.first,
    book['edition'],
    book['publisher'],
  ].map(importKey).join('|');
  return 'bib:$parts|${book['year'] ?? ''}';
}

/// Whether [value] is a Dewey Decimal number, such as `823.914` or `823.914 NAR`.
bool isValidDdc(String value) =>
    value.trim().isNotEmpty &&
    value.length <= 64 &&
    RegExp(r'^\d{1,3}(?:\.\d+)*(?:\s*[^\d\s].*)?$').hasMatch(value);
