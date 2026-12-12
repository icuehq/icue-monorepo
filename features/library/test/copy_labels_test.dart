import 'package:flutter_test/flutter_test.dart';
import 'package:school_library/src/models/library_copies.dart';
import 'package:school_library/src/ui/catalogue/widgets/copy_labels.dart';

void main() {
  test('24 stickers fill one A4 sheet and the 25th starts another', () {
    List<CopyLabel> labels(int count) => [
      for (var number = 1; number <= count; number++)
        (
          title: 'A Brief History of Time',
          barcode: 'LB${'$number'.padLeft(6, '0')}',
          shelf: number.isOdd ? 'Rack A / Shelf 3' : null,
        ),
    ];
    int sheets(int count) =>
        copyLabelSheets(labels(count)).document.pdfPageList.pages.length;

    expect(sheets(1), 1);
    expect(sheets(24), 1);
    expect(sheets(25), 2);
    expect(sheets(2500), 105);
  });

  test('a barcode Code 128 cannot hold does not stop the print', () async {
    final sheet = copyLabelSheets([
      (title: 'Plain', barcode: 'LB000001', shelf: null),
      (title: 'Long dash', barcode: 'ACC–12', shelf: null),
    ]);
    expect(await sheet.save(), isNotEmpty);
  });
}
