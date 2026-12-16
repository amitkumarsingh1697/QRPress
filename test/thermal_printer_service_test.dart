import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:qrpress/services/thermal_printer_service.dart';

/// Build a PNG holding a black square on white (or inverted).
Uint8List pngWithSquare({required bool inverted}) {
  final image = img.Image(width: 32, height: 32);
  final bg = inverted ? 0 : 255;
  final fg = inverted ? 255 : 0;
  img.fill(image, color: img.ColorRgb8(bg, bg, bg));
  img.fillRect(
    image,
    x1: 8,
    y1: 8,
    x2: 23,
    y2: 23,
    color: img.ColorRgb8(fg, fg, fg),
  );
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  group('ThermalPrinterService.buildEscPos', () {
    test('emits ESC @ init, centre align and GS v 0 raster header', () {
      final bytes = ThermalPrinterService.buildEscPos(
        pngWithSquare(inverted: false),
        paperWidthMm: 80,
      );

      expect(bytes.sublist(0, 2), [0x1B, 0x40]); // initialise
      expect(bytes.sublist(2, 5), [0x1B, 0x61, 0x01]); // centre
      expect(bytes.sublist(5, 9), [0x1D, 0x76, 0x30, 0x00]); // GS v 0

      // 80 mm paper -> 576 dots -> 72 bytes per row; height 576 = 0x0240.
      expect(bytes[9], 72); // xL
      expect(bytes[10], 0); // xH
      expect(bytes[11], 576 & 0xFF); // yL
      expect(bytes[12], 576 >> 8); // yH
    });

    test('58 mm paper uses 384 dots (48 bytes per row)', () {
      final bytes = ThermalPrinterService.buildEscPos(
        pngWithSquare(inverted: false),
        paperWidthMm: 58,
      );
      expect(bytes[9], 48);
      expect(bytes[10], 0);
    });

    test('ends with a paper cut', () {
      final bytes = ThermalPrinterService.buildEscPos(
        pngWithSquare(inverted: false),
      );
      expect(bytes.sublist(bytes.length - 4), [0x1D, 0x56, 0x42, 0x00]);
    });

    test('inverted (dark background) images still produce ink bits', () {
      final normal = ThermalPrinterService.buildEscPos(
        pngWithSquare(inverted: false),
      );
      final inverted = ThermalPrinterService.buildEscPos(
        pngWithSquare(inverted: true),
      );

      int inkBits(List<int> b) {
        // Raster data starts at offset 13 and runs for 72*576 bytes.
        var count = 0;
        for (final byte in b.sublist(13, 13 + 72 * 576)) {
          for (var bit = 0; bit < 8; bit++) {
            if (byte & (0x80 >> bit) != 0) count++;
          }
        }
        return count;
      }

      // Both polarities should print the modules: roughly the same ink.
      expect(inkBits(inverted), greaterThan(0));
      expect(inkBits(inverted), closeTo(inkBits(normal), 2000));
    });

    test('throws on undecodable input', () {
      expect(
        () => ThermalPrinterService.buildEscPos(Uint8List(0)),
        throwsFormatException,
      );
    });
  });
}
