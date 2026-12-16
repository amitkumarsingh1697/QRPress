import 'dart:typed_data';

/// Web/stub implementation: the browser has no app-documents filesystem.
bool fileExists(String? path) => false;

Uint8List? readFileBytes(String? path) => null;

Future<String?> saveLogoCopy(Uint8List bytes) async => null;

Future<String?> writeTempPng(Uint8List bytes) async => null;

Future<bool> saveToGallery(Uint8List bytes, String name) async => false;
