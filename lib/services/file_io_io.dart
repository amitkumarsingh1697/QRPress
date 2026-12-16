import 'dart:io';
import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

/// Mobile/desktop implementation backed by dart:io.
bool fileExists(String? path) =>
    path != null && path.isNotEmpty && File(path).existsSync();

Uint8List? readFileBytes(String? path) {
  if (!fileExists(path)) return null;
  try {
    return File(path!).readAsBytesSync();
  } catch (_) {
    return null;
  }
}

/// Copy a picked logo into app documents so history entries keep working.
Future<String?> saveLogoCopy(Uint8List bytes) async {
  try {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/logos')..createSync(recursive: true);
    final file = File(
        '${dir.path}/logo_${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(bytes);
    return file.path;
  } catch (_) {
    return null;
  }
}

Future<String?> writeTempPng(Uint8List bytes) async {
  try {
    final dir = await getTemporaryDirectory();
    final file = File(
        '${dir.path}/qr_${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(bytes);
    return file.path;
  } catch (_) {
    return null;
  }
}

Future<bool> saveToGallery(Uint8List bytes, String name) async {
  try {
    await Gal.putImageBytes(bytes, name: name);
    return true;
  } catch (_) {
    return false;
  }
}
