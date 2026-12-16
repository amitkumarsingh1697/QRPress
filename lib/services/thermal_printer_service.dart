import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';

import '../models/qr_models.dart';
import 'tcp_print.dart';

/// Printing to ESC/POS thermal label/receipt printers.
///
/// Two transports are supported:
///  * Bluetooth LE (most 58 mm / 80 mm thermal printers expose BLE), and
///  * raw TCP socket on port 9100 (network thermal printers).
///
/// System printers (AirPrint, Android print framework, USB) are handled
/// separately by `SystemPrintService`, which opens the native print dialog.
class ThermalPrinterService {
  ThermalPrinterService._();

  /// Printable dots across the paper at 203 dpi:
  /// 58 mm paper ≈ 48 mm printable, 80 mm paper ≈ 72 mm printable.
  static int dotsForPaperWidth(int paperWidthMm) =>
      paperWidthMm <= 58 ? 384 : 576;

  /// Build an ESC/POS byte stream that prints [pngBytes] as a centred
  /// black-and-white raster image using `GS v 0`, followed by an optional
  /// caption and a paper cut.
  ///
  /// The image is thresholded to 1-bit. The top-left (quiet-zone) pixel
  /// decides the polarity, so dark-background QR codes are printed as black
  /// modules on white instead of a solid black block.
  static List<int> buildEscPos(
    Uint8List pngBytes, {
    int paperWidthMm = 80,
    String? caption,
    bool cut = true,
  }) {
    final decoded = img.decodeImage(pngBytes);
    if (decoded == null) {
      throw const FormatException('Could not decode the QR image.');
    }

    final targetDots = dotsForPaperWidth(paperWidthMm);
    final resized = decoded.width == targetDots
        ? decoded
        : img.copyResize(decoded,
            width: targetDots, interpolation: img.Interpolation.nearest);
    final gray = img.grayscale(resized);
    final width = gray.width;
    final height = gray.height;
    final bytesPerRow = (width + 7) ~/ 8;

    // Polarity from the quiet zone (top-left corner is background).
    final corner = gray.getPixel(0, 0);
    final cornerLuminance = (corner.r + corner.g + corner.b) ~/ 3;
    final cornerIsDark = cornerLuminance < 128;

    final bytes = <int>[
      0x1B, 0x40, // ESC @ — initialise printer
      0x1B, 0x61, 0x01, // ESC a 1 — centre alignment
      0x1D, 0x76, 0x30, 0x00, // GS v 0 — print raster bit image
      bytesPerRow & 0xFF, (bytesPerRow >> 8) & 0xFF, // xL xH
      height & 0xFF, (height >> 8) & 0xFF, // yL yH
    ];

    for (var y = 0; y < height; y++) {
      var byte = 0;
      for (var x = 0; x < width; x++) {
        final p = gray.getPixel(x, y);
        final lum = (p.r + p.g + p.b) ~/ 3;
        final isInk = cornerIsDark ? lum > 128 : lum < 128;
        if (isInk) byte |= 0x80 >> (x % 8);
        if (x % 8 == 7 || x == width - 1) {
          bytes.add(byte);
          byte = 0;
        }
      }
    }

    if (caption != null && caption.trim().isNotEmpty) {
      bytes.addAll([0x1B, 0x61, 0x01]); // centre
      // ESC/POS text is single-byte; non-ASCII is replaced rather than sent.
      final safe = caption.trim().replaceAll(RegExp(r'[^\x20-\x7E]'), '?');
      bytes.addAll(safe.codeUnits);
      bytes.addAll([0x0A]);
    }

    bytes.addAll([0x1B, 0x64, 0x03]); // ESC d 3 — feed 3 lines
    if (cut) bytes.addAll([0x1D, 0x56, 0x42, 0x00]); // GS V 66 0 — cut
    return bytes;
  }

  // ---------------------------------------------------------------- Bluetooth

  /// Ask for the runtime permissions BLE scanning needs (Android 12+ uses
  /// BLUETOOTH_SCAN/CONNECT; older Android needs location for scanning).
  static Future<bool> ensureBluetoothPermissions() async {
    try {
      final scan = await Permission.bluetoothScan.request();
      final connect = await Permission.bluetoothConnect.request();
      if (scan.isGranted || connect.isGranted) return true;
      final location = await Permission.locationWhenInUse.request();
      return location.isGranted || scan.isGranted;
    } catch (_) {
      return true; // e.g. iOS, where the OS prompts natively.
    }
  }

  /// Scan for nearby BLE devices. Emits the accumulated device list;
  /// completes after [timeout].
  static Stream<List<DiscoveredPrinter>> scanDevices({
    Duration timeout = const Duration(seconds: 12),
  }) async* {
    final seen = <String, DiscoveredPrinter>{};
    final sub = FlutterBluePlus.scanResults.listen((results) {
      for (final r in results) {
        final name = r.advertisementData.advName.isNotEmpty
            ? r.advertisementData.advName
            : r.device.platformName;
        if (name.isEmpty) continue;
        seen[r.device.remoteId.str] =
            DiscoveredPrinter(id: r.device.remoteId.str, name: name);
      }
    });
    try {
      await FlutterBluePlus.startScan(timeout: timeout);
      // Yield periodic snapshots until the scan finishes.
      while (FlutterBluePlus.isScanningNow) {
        yield seen.values.toList();
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
      yield seen.values.toList();
    } finally {
      await sub.cancel();
      await FlutterBluePlus.stopScan();
    }
  }

  static BluetoothDevice _deviceFromId(String id) =>
      BluetoothDevice.fromId(id);

  /// Print raw ESC/POS [bytes] to a BLE thermal printer by device id.
  static Future<void> printViaBluetooth(String deviceId, List<int> bytes) async {
    final device = _deviceFromId(deviceId);
    await device.connect(timeout: const Duration(seconds: 15));
    try {
      try {
        await device.requestMtu(512);
      } catch (_) {
        // MTU negotiation is best-effort; writes fall back to small chunks.
      }
      final services = await device.discoverServices();

      BluetoothCharacteristic? fallback;
      BluetoothCharacteristic? chosen;
      for (final service in services) {
        for (final c in service.characteristics) {
          if (c.properties.writeWithoutResponse) {
            chosen ??= c;
          } else if (c.properties.write) {
            fallback ??= c;
          }
        }
      }
      final characteristic = chosen ?? fallback;
      if (characteristic == null) {
        throw StateError(
          'No writable Bluetooth characteristic found on this device. '
          'It may not be an ESC/POS thermal printer.',
        );
      }
      final withoutResponse = characteristic.properties.writeWithoutResponse;

      // 180-byte chunks are safe for the default BLE MTU and still fast.
      const chunkSize = 180;
      for (var i = 0; i < bytes.length; i += chunkSize) {
        final end = i + chunkSize > bytes.length ? bytes.length : i + chunkSize;
        await characteristic.write(
          bytes.sublist(i, end),
          withoutResponse: withoutResponse,
        );
        if (withoutResponse) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      }
    } finally {
      await device.disconnect();
    }
  }

  // ---------------------------------------------------------------------- TCP

  /// Print raw ESC/POS [bytes] to a network printer at [ip]:[port]
  /// (9100 is the standard raw ESC/POS port).
  static Future<void> printViaTcp(
    String ip,
    int port,
    List<int> bytes,
  ) =>
      tcpPrint(ip, port, bytes);
}
