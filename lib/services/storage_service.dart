import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/qr_models.dart';

/// Persists QR history and the last-used printer in SharedPreferences.
class StorageService {
  StorageService._();

  static const _historyKey = 'qr_history_v1';
  static const _printerKey = 'saved_printer_v1';

  static Future<List<QrEntry>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) return const [];
    return QrEntry.decodeList(raw);
  }

  static Future<void> saveHistory(List<QrEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_historyKey, QrEntry.encodeList(entries));
  }

  static Future<SavedPrinter> loadPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_printerKey);
    if (raw == null || raw.isEmpty) return const SavedPrinter();
    try {
      return SavedPrinter.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return const SavedPrinter();
    }
  }

  static Future<void> savePrinter(SavedPrinter printer) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_printerKey, jsonEncode(printer.toJson()));
  }
}
