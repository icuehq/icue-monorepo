import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:school_library/src/models/library_copies.dart';

// 50 × 25 mm stickers on A4, 3 across and 8 down, 10 mm apart.
// Not a standard pre-cut sheet, so each sticker has a cut line. Change here for another sheet.
const _columns = 3;
const labelsPerSheet = _columns * 8;
const _labelWidth = 50 * PdfPageFormat.mm;
const _labelHeight = 25 * PdfPageFormat.mm;
const _gap = 10 * PdfPageFormat.mm;
const _sheetLeft = 20 * PdfPageFormat.mm;
const _sheetTop = 13.5 * PdfPageFormat.mm;

/// Code 128 throws on anything else, which would stop the whole print.
final _printableBarcode = RegExp(r'^[\x20-\x7E]+$');

/// One Code 128 sticker per copy (FRS 11.5); opens the print / share sheet.
Future<void> shareCopyLabels(List<CopyLabel> labels) async => shareLabelPdf(
  await copyLabelSheets(labels, images: await labelTextImages(labels)).save(),
);

/// Opens the print / share sheet for saved [copyLabelSheets].
Future<void> shareLabelPdf(Uint8List pdf) =>
    Printing.layoutPdf(name: 'book-labels', onLayout: (_) => pdf);

/// What the PDF's built-in font can write. The `pdf` package cannot shape Indic scripts, even with their fonts.
final _latin = RegExp(r'^[\x20-\x7E\xA0-\xFF]*$');

const _titleSize = 6.0;
const _shelfSize = 5.0;
const _textWidth = _labelWidth - 6 * PdfPageFormat.mm;

/// The titles and shelves the PDF cannot write itself (Telugu, Hindi…), drawn by Flutter as pictures.
Future<Map<String, pw.ImageProvider>> labelTextImages(
  List<CopyLabel> labels,
) async {
  final sizes = <String, double>{
    for (final label in labels) ...{
      if (!_latin.hasMatch(label.title)) label.title: _titleSize,
      if (label.shelf case final shelf? when !_latin.hasMatch(shelf))
        shelf: _shelfSize,
    },
  };
  if (sizes.isEmpty) return const {};
  await _loadFonts(sizes.keys.join());
  return {
    for (final MapEntry(:key, :value) in sizes.entries)
      key: await _textImage(key, value),
  };
}

/// Web downloads a script's font only after first laying its text out; wait for that, at most 3 seconds.
Future<void> _loadFonts(String text) async {
  final loaded = Completer<void>();
  void onLoaded() {
    if (!loaded.isCompleted) loaded.complete();
  }

  PaintingBinding.instance.systemFonts.addListener(onLoaded);
  _painter(text, _titleSize).dispose();
  await loaded.future.timeout(const Duration(seconds: 3), onTimeout: () {});
  PaintingBinding.instance.systemFonts.removeListener(onLoaded);
}

TextPainter _painter(String text, double size) => TextPainter(
  text: TextSpan(
    text: text,
    style: TextStyle(fontSize: size, color: const Color(0xFF000000)),
  ),
  maxLines: 1,
  textDirection: TextDirection.ltr,
)..layout(maxWidth: _textWidth);

Future<pw.ImageProvider> _textImage(String text, double size) async {
  // Eight pixels a point is about 600 dpi, so small letters stay sharp on paper.
  const scale = 8.0;
  final painter = _painter(text, size);
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder)..scale(scale), Offset.zero);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (_textWidth * scale).ceil(),
    (painter.height * scale).ceil(),
  );
  final bytes = await image.toByteData();
  final result = pw.RawImage(
    bytes: bytes!.buffer.asUint8List(),
    width: image.width,
    height: image.height,
  );
  painter.dispose();
  picture.dispose();
  image.dispose();
  return result;
}

/// A4 sticker sheets filled left to right, top to bottom.
pw.Document copyLabelSheets(
  List<CopyLabel> labels, {
  Map<String, pw.ImageProvider> images = const {},
}) {
  final doc = pw.Document();
  for (var start = 0; start < labels.length; start += labelsPerSheet) {
    final sheet = labels.sublist(
      start,
      min(start + labelsPerSheet, labels.length),
    );
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Stack(
          children: [
            for (final (index, label) in sheet.indexed)
              pw.Positioned(
                left: _sheetLeft + index % _columns * (_labelWidth + _gap),
                top: _sheetTop + index ~/ _columns * (_labelHeight + _gap),
                child: _sticker(label, images),
              ),
          ],
        ),
      ),
    );
  }
  return doc;
}

pw.Widget _line(
  String text,
  double size,
  Map<String, pw.ImageProvider> images,
) => switch (images[text]) {
  final image? => pw.Image(
    image,
    width: _textWidth,
    alignment: pw.Alignment.centerLeft,
  ),
  null => pw.Text(
    text,
    maxLines: 1,
    overflow: pw.TextOverflow.clip,
    style: pw.TextStyle(fontSize: size),
  ),
};

pw.Widget _sticker(CopyLabel label, Map<String, pw.ImageProvider> images) =>
    pw.Container(
      width: _labelWidth,
      height: _labelHeight,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
      ),
      // The side padding is the blank margin scanners need around the bars.
      padding: const pw.EdgeInsets.symmetric(
        horizontal: 3 * PdfPageFormat.mm,
        vertical: 1.5 * PdfPageFormat.mm,
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _line(label.title, _titleSize, images),
          pw.SizedBox(height: 1),
          pw.Expanded(
            child: _printableBarcode.hasMatch(label.barcode)
                ? pw.BarcodeWidget(
                    barcode: pw.Barcode.code128(),
                    data: label.barcode,
                    textStyle: const pw.TextStyle(
                      fontSize: 7,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  )
                : pw.Text(
                    'Cannot print this barcode: it has characters other than English letters, numbers and symbols.',
                    style: const pw.TextStyle(fontSize: 6),
                  ),
          ),
          if (label.shelf case final shelf?) _line(shelf, _shelfSize, images),
        ],
      ),
    );
