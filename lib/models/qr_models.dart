import 'dart:convert';

import 'package:flutter/material.dart';

/// The kind of content encoded in a QR code.
enum QrContentType {
  text('Text', Icons.text_fields),
  url('Web link', Icons.link),
  wifi('Wi-Fi', Icons.wifi),
  contact('Contact', Icons.person),
  phone('Phone', Icons.phone),
  sms('SMS', Icons.sms),
  email('Email', Icons.email);

  const QrContentType(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// QR error-correction levels (higher = more damage tolerance, denser code).
enum QrErrorLevel {
  l('L · 7%', 1),
  m('M · 15%', 0),
  q('Q · 25%', 3),
  h('H · 30%', 2);

  const QrErrorLevel(this.label, this.qrValue);

  final String label;

  /// Value expected by qr_flutter's `QrErrorCorrectLevel` constants:
  /// L = 1, M = 0, Q = 3, H = 2.
  final int qrValue;
}

/// A saved QR code in the user's history.
@immutable
class QrEntry {
  const QrEntry({
    required this.id,
    required this.type,
    required this.payload,
    required this.fields,
    required this.caption,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.errorLevel,
    required this.createdAt,
    this.logoPath,
    this.workspaceId = 'personal',
  });

  final String id;
  final QrContentType type;

  /// The fully-encoded payload that is drawn into the QR code.
  final String payload;

  /// Raw form fields (per type) so the entry can be re-opened for editing.
  final Map<String, String> fields;

  final String caption;
  final int foregroundColor;
  final int backgroundColor;
  final QrErrorLevel errorLevel;
  final DateTime createdAt;
  final String? logoPath;

  /// SaaS tenant this code belongs to (see `saas_models.Workspace`).
  final String workspaceId;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'payload': payload,
        'fields': fields,
        'caption': caption,
        'foregroundColor': foregroundColor,
        'backgroundColor': backgroundColor,
        'errorLevel': errorLevel.name,
        'createdAt': createdAt.toIso8601String(),
        'logoPath': logoPath,
        'workspaceId': workspaceId,
      };

  factory QrEntry.fromJson(Map<String, dynamic> json) {
    final fields = <String, String>{};
    (json['fields'] as Map?)?.forEach((k, v) => fields['$k'] = '$v');
    return QrEntry(
      id: json['id'] as String? ?? '',
      type: QrContentType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => QrContentType.text,
      ),
      payload: json['payload'] as String? ?? '',
      fields: fields,
      caption: json['caption'] as String? ?? '',
      foregroundColor: json['foregroundColor'] as int? ?? 0xFF000000,
      backgroundColor: json['backgroundColor'] as int? ?? 0xFFFFFFFF,
      errorLevel: QrErrorLevel.values.firstWhere(
        (e) => e.name == json['errorLevel'],
        orElse: () => QrErrorLevel.m,
      ),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      logoPath: json['logoPath'] as String?,
      workspaceId: json['workspaceId'] as String? ?? 'personal',
    );
  }

  static int _idCounter = 0;

  static String newId() =>
      '${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}';

  static String encodeList(List<QrEntry> entries) =>
      jsonEncode(entries.map((e) => e.toJson()).toList());

  static List<QrEntry> decodeList(String raw) {
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => QrEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }
}

/// Layouts offered for system (PDF) printing.
enum PrintLayout {
  single('Single large QR', 1, 1),
  grid2x2('Grid 2 × 2', 2, 2),
  grid2x3('Grid 2 × 3', 2, 3),
  grid3x4('Grid 3 × 4', 3, 4),
  grid4x6('Grid 4 × 6', 4, 6);

  const PrintLayout(this.label, this.columns, this.rows);

  final String label;
  final int columns;
  final int rows;
}

/// Where the print job goes.
enum PrintDestination {
  system('System printer', Icons.print),
  bluetooth('Bluetooth thermal', Icons.bluetooth),
  wifi('Wi-Fi thermal (9100)', Icons.wifi_tethering);

  const PrintDestination(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// A Bluetooth device found while scanning for a thermal printer.
class DiscoveredPrinter {
  const DiscoveredPrinter({required this.id, required this.name});

  final String id;
  final String name;
}

/// The last-used thermal printer, remembered between launches.
@immutable
class SavedPrinter {
  const SavedPrinter({
    this.bluetoothId,
    this.bluetoothName,
    this.ip,
    this.port = 9100,
    this.paperWidthMm = 80,
  });

  final String? bluetoothId;
  final String? bluetoothName;
  final String? ip;
  final int port;
  final int paperWidthMm;

  SavedPrinter copyWith({
    String? bluetoothId,
    String? bluetoothName,
    String? ip,
    int? port,
    int? paperWidthMm,
  }) =>
      SavedPrinter(
        bluetoothId: bluetoothId ?? this.bluetoothId,
        bluetoothName: bluetoothName ?? this.bluetoothName,
        ip: ip ?? this.ip,
        port: port ?? this.port,
        paperWidthMm: paperWidthMm ?? this.paperWidthMm,
      );

  Map<String, dynamic> toJson() => {
        'bluetoothId': bluetoothId,
        'bluetoothName': bluetoothName,
        'ip': ip,
        'port': port,
        'paperWidthMm': paperWidthMm,
      };

  factory SavedPrinter.fromJson(Map<String, dynamic> json) => SavedPrinter(
        bluetoothId: json['bluetoothId'] as String?,
        bluetoothName: json['bluetoothName'] as String?,
        ip: json['ip'] as String?,
        port: json['port'] as int? ?? 9100,
        paperWidthMm: json['paperWidthMm'] as int? ?? 80,
      );

  String describe() {
    if (bluetoothName != null) return 'Bluetooth · $bluetoothName';
    if (ip != null) return 'Wi-Fi · $ip:$port';
    return 'No printer saved yet';
  }
}
