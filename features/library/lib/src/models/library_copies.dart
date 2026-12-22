import 'package:icue_firebase/icue_firebase.dart';
import 'package:school_library/src/models/library_copies.g.dart';

export 'library_copies.g.dart';

const copyConditions = ['good', 'fair', 'poor'];

/// What a copy's barcode sticker prints.
typedef CopyLabel = ({String title, String barcode, String? shelf});

extension LibraryCopyMembers on LibraryCopy {
  /// Lost and withdrawn copies are final; issued/in-transit belong to circulation.
  bool get canChangeStatus =>
      manualCopyStatuses.contains(status) &&
      !terminalCopyStatuses.contains(status);
}

/// The highest of [values] that is a plain number, which numbering continues from; 0 when none is.
// shortcut: digits only, so `ACC-12` or `2024/001` are not continued; add a per-branch format when a school needs one.
int highestAccession(Iterable<String> values) => values.fold(0, (
  highest,
  value,
) {
  final number = RegExp(r'^\d{1,9}$').hasMatch(value) ? int.parse(value) : 0;
  return number > highest ? number : highest;
});

/// Each copy's accession number: the one typed ([accessions]), else its [barcodes] entry when that is
/// a plain number, since the two name the same thing. Null when no copy has one.
List<String>? accessionsFor(List<String>? barcodes, List<String>? accessions) {
  if (barcodes == null) return accessions;
  final numbers = [
    for (final (index, barcode) in barcodes.indexed)
      switch (accessions?.elementAtOrNull(index) ?? '') {
        '' => highestAccession([barcode]) > 0 ? barcode : '',
        final typed => typed,
      },
  ];
  return numbers.every((number) => number.isEmpty) ? accessions : numbers;
}
