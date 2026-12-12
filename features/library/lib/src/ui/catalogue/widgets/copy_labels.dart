import 'dart:math';
import 'dart:typed_data';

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
Future<void> shareCopyLabels(List<CopyLabel> labels) async =>
    shareLabelPdf(await copyLabelSheets(labels).save());

/// Opens the print / share sheet for saved [copyLabelSheets].
Future<void> shareLabelPdf(Uint8List pdf) =>
    Printing.layoutPdf(name: 'book-labels', onLayout: (_) => pdf);

/// A4 sticker sheets filled left to right, top to bottom.
pw.Document copyLabelSheets(List<CopyLabel> labels) {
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
                child: _sticker(label),
              ),
          ],
        ),
      ),
    );
  }
  return doc;
}

pw.Widget _sticker(CopyLabel label) => pw.Container(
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
      pw.Text(
        label.title,
        maxLines: 1,
        overflow: pw.TextOverflow.clip,
        style: const pw.TextStyle(fontSize: 6),
      ),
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
      if (label.shelf != null)
        pw.Text(
          label.shelf!,
          maxLines: 1,
          style: const pw.TextStyle(fontSize: 5),
        ),
    ],
  ),
);
