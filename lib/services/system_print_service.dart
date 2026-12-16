import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/qr_models.dart';

/// Printing through the operating system's print framework.
///
/// On iOS this opens the AirPrint dialog; on Android it opens the system
/// print service. That means *any* printer the phone knows about — Wi-Fi,
/// USB, Bluetooth, cloud printers, virtual "Save as PDF" — can be used,
/// with no per-printer code.
class SystemPrintService {
  SystemPrintService._();

  /// Paper presets offered in the print sheet.
  static final List<(String, PdfPageFormat)> paperFormats = [
    ('A4', PdfPageFormat.a4),
    ('A5', PdfPageFormat.a5),
    ('Letter', PdfPageFormat.letter),
    ('Label 100 × 150 mm',
        PdfPageFormat(100 * PdfPageFormat.mm, 150 * PdfPageFormat.mm)),
    ('Thermal roll 80 mm',
        PdfPageFormat(80 * PdfPageFormat.mm, 140 * PdfPageFormat.mm)),
  ];

  /// Open the native print dialog for a document holding [qrPngBytes].
  static Future<void> printViaSystem({
    required Uint8List qrPngBytes,
    required String caption,
    required String payload,
    required PdfPageFormat format,
    required PrintLayout layout,
  }) async {
    await Printing.layoutPdf(
      name: 'QR Code${caption.isEmpty ? '' : ' - $caption'}',
      onLayout: (_) async => buildPdfBytes(
        qrPngBytes: qrPngBytes,
        caption: caption,
        payload: payload,
        format: format,
        layout: layout,
      ),
    );
  }

  /// Build the print-ready PDF document.
  static Future<Uint8List> buildPdfBytes({
    required Uint8List qrPngBytes,
    required String caption,
    required String payload,
    required PdfPageFormat format,
    required PrintLayout layout,
  }) async {
    final doc = pw.Document(
      title: caption.isEmpty ? 'QR Code' : caption,
      author: 'QRPress',
    );
    final image = pw.MemoryImage(qrPngBytes);

    if (layout == PrintLayout.single) {
      doc.addPage(
        pw.Page(
          pageFormat: format,
          margin: pw.EdgeInsets.all(18 * PdfPageFormat.mm),
          build: (_) {
            final qrSize = math.min(
              format.availableWidth * 0.72,
              format.availableHeight * 0.62,
            );
            return pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (caption.trim().isNotEmpty) ...[
                  pw.Text(
                    caption.trim(),
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 8 * PdfPageFormat.mm),
                ],
                pw.Image(image, width: qrSize, height: qrSize),
                pw.SizedBox(height: 6 * PdfPageFormat.mm),
                pw.Text(
                  payload.split('\n').first,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
              ],
            );
          },
        ),
      );
    } else {
      final cols = layout.columns;
      final rows = layout.rows;
      final margin = 10 * PdfPageFormat.mm;
      final cellW = (format.availableWidth - margin * 2) / cols;
      final cellH = (format.availableHeight - margin * 2) / rows;
      final qrSize = math.min(cellW, cellH) * 0.70;

      doc.addPage(
        pw.Page(
          pageFormat: format,
          margin: pw.EdgeInsets.all(margin),
          build: (_) => pw.Column(
            children: [
              for (var r = 0; r < rows; r++)
                pw.Row(
                  children: [
                    for (var c = 0; c < cols; c++)
                      pw.Container(
                        width: cellW,
                        height: cellH,
                        padding: pw.EdgeInsets.all(2 * PdfPageFormat.mm),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(
                            color: PdfColors.grey400,
                            width: 0.5,
                          ),
                        ),
                        child: pw.Column(
                          mainAxisAlignment: pw.MainAxisAlignment.center,
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            pw.Image(image, width: qrSize, height: qrSize),
                            if (caption.trim().isNotEmpty) ...[
                              pw.SizedBox(height: 2 * PdfPageFormat.mm),
                              pw.Text(
                                caption.trim(),
                                maxLines: 2,
                                textAlign: pw.TextAlign.center,
                                style: pw.TextStyle(
                                  fontSize: 10,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      );
    }
    return doc.save();
  }

  /// Print a whole batch (retail label run) through the system dialog.
  static Future<void> printBatchViaSystem({
    required List<({Uint8List pngBytes, String caption, String payload})>
        items,
    required PdfPageFormat format,
    required PrintLayout layout,
  }) async {
    await Printing.layoutPdf(
      name: 'QRPress batch labels (${items.length})',
      onLayout: (_) async => buildBatchPdfBytes(
        items: items,
        format: format,
        layout: layout,
      ),
    );
  }

  /// Build a multi-page PDF: one large QR per page, or grid label sheets
  /// chunked across as many pages as the batch needs.
  static Future<Uint8List> buildBatchPdfBytes({
    required List<({Uint8List pngBytes, String caption, String payload})>
        items,
    required PdfPageFormat format,
    required PrintLayout layout,
  }) async {
    final doc = pw.Document(title: 'QRPress batch labels', author: 'QRPress');

    if (layout == PrintLayout.single) {
      for (final item in items) {
        doc.addPage(
          pw.Page(
            pageFormat: format,
            margin: pw.EdgeInsets.all(18 * PdfPageFormat.mm),
            build: (_) {
              final qrSize = math.min(
                format.availableWidth * 0.72,
                format.availableHeight * 0.62,
              );
              return pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Image(pw.MemoryImage(item.pngBytes),
                      width: qrSize, height: qrSize),
                  if (item.caption.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 6 * PdfPageFormat.mm),
                    pw.Text(
                      item.caption.trim(),
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        );
      }
      return doc.save();
    }

    final cols = layout.columns;
    final rows = layout.rows;
    final perPage = cols * rows;
    final margin = 10 * PdfPageFormat.mm;
    final cellW = (format.availableWidth - margin * 2) / cols;
    final cellH = (format.availableHeight - margin * 2) / rows;
    final qrSize = math.min(cellW, cellH) * 0.70;

    for (var start = 0; start < items.length; start += perPage) {
      final pageItems =
          items.sublist(start, math.min(start + perPage, items.length));
      doc.addPage(
        pw.Page(
          pageFormat: format,
          margin: pw.EdgeInsets.all(margin),
          build: (_) => pw.Column(
            children: [
              for (var r = 0; r < rows; r++)
                pw.Row(
                  children: [
                    for (var c = 0; c < cols; c++)
                      pw.Container(
                        width: cellW,
                        height: cellH,
                        padding:
                            pw.EdgeInsets.all(2 * PdfPageFormat.mm),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(
                            color: PdfColors.grey400,
                            width: 0.5,
                          ),
                        ),
                        child: () {
                          final idx = r * cols + c;
                          if (idx >= pageItems.length) {
                            return pw.SizedBox();
                          }
                          final item = pageItems[idx];
                          return pw.Column(
                            mainAxisAlignment: pw.MainAxisAlignment.center,
                            crossAxisAlignment: pw.CrossAxisAlignment.center,
                            children: [
                              pw.Image(pw.MemoryImage(item.pngBytes),
                                  width: qrSize, height: qrSize),
                              if (item.caption.trim().isNotEmpty) ...[
                                pw.SizedBox(height: 2 * PdfPageFormat.mm),
                                pw.Text(
                                  item.caption.trim(),
                                  maxLines: 2,
                                  textAlign: pw.TextAlign.center,
                                  style: pw.TextStyle(
                                    fontSize: 10,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                              ],
                            ],
                          );
                        }(),
                      ),
                  ],
                ),
            ],
          ),
        ),
      );
    }
    return doc.save();
  }
}
