import '../models/qr_models.dart';

/// Builds standard QR payload strings from form fields and validates them.
///
/// Encodings follow the de-facto QR content standards understood by every
/// phone camera (ZXing / iOS / Android):
///  * Wi-Fi: `WIFI:T:WPA;S:<ssid>;P:<password>;;`
///  * Phone: `tel:<number>`
///  * SMS:   `SMSTO:<number>:<message>`
///  * Email: `mailto:<addr>?subject=...&body=...`
///  * Contact: vCard 3.0 (`BEGIN:VCARD ... END:VCARD`)
class QrPayloadService {
  const QrPayloadService._();

  /// Escape the reserved characters of the Wi-Fi QR format.
  static String _escapeWifi(String value) => value
      .replaceAll(r'\', r'\\')
      .replaceAll(';', r'\;')
      .replaceAll(',', r'\,')
      .replaceAll(':', r'\:')
      .replaceAll('"', r'\"');

  /// Keep only characters valid in a phone number (digits, +, *, #).
  static String _sanitizePhone(String value) =>
      value.replaceAll(RegExp(r'[^0-9+*#]'), '');

  static String buildPayload(QrContentType type, Map<String, String> f) {
    switch (type) {
      case QrContentType.text:
        return f['text']?.trim() ?? '';
      case QrContentType.url:
        final raw = f['url']?.trim() ?? '';
        if (raw.isEmpty) return '';
        return (raw.startsWith('http://') || raw.startsWith('https://'))
            ? raw
            : 'https://$raw';
      case QrContentType.wifi:
        final ssid = _escapeWifi(f['ssid']?.trim() ?? '');
        final password = _escapeWifi(f['password'] ?? '');
        final hidden = (f['hidden'] ?? 'false') == 'true';
        final security = password.isEmpty ? 'nopass' : 'WPA';
        return 'WIFI:T:$security;S:$ssid;P:$password;'
            'H:${hidden ? 'true' : 'false'};;';
      case QrContentType.contact:
        final lines = <String>[
          'BEGIN:VCARD',
          'VERSION:3.0',
          if ((f['name'] ?? '').trim().isNotEmpty)
            'FN:${f['name']!.trim()}',
          if ((f['org'] ?? '').trim().isNotEmpty) 'ORG:${f['org']!.trim()}',
          if (_sanitizePhone(f['phone'] ?? '').isNotEmpty)
            'TEL:${_sanitizePhone(f['phone']!)}',
          if ((f['email'] ?? '').trim().isNotEmpty)
            'EMAIL:${f['email']!.trim()}',
          if ((f['website'] ?? '').trim().isNotEmpty)
            'URL:${f['website']!.trim()}',
          'END:VCARD',
        ];
        return lines.join('\n');
      case QrContentType.phone:
        return 'tel:${_sanitizePhone(f['phone'] ?? '')}';
      case QrContentType.sms:
        final number = _sanitizePhone(f['phone'] ?? '');
        final message = f['message'] ?? '';
        return message.isEmpty ? 'SMSTO:$number' : 'SMSTO:$number:$message';
      case QrContentType.email:
        final addr = f['email']?.trim() ?? '';
        final subject = f['subject']?.trim() ?? '';
        final body = f['body']?.trim() ?? '';
        final params = <String>[];
        if (subject.isNotEmpty) {
          params.add('subject=${Uri.encodeQueryComponent(subject)}');
        }
        if (body.isNotEmpty) {
          params.add('body=${Uri.encodeQueryComponent(body)}');
        }
        return params.isEmpty ? 'mailto:$addr' : 'mailto:$addr?${params.join('&')}';
    }
  }

  /// Returns a human-readable error, or null when the fields are printable.
  static String? validate(QrContentType type, Map<String, String> f) {
    bool empty(String? v) => (v ?? '').trim().isEmpty;

    switch (type) {
      case QrContentType.text:
        return empty(f['text']) ? 'Please enter some text.' : null;
      case QrContentType.url:
        if (empty(f['url'])) return 'Please enter a web address.';
        final host = (f['url']!.trim()).replaceFirst(RegExp(r'^https?://'), '');
        return host.split('/').first.contains('.')
            ? null
            : 'That does not look like a valid web address.';
      case QrContentType.wifi:
        return empty(f['ssid']) ? 'Please enter the Wi-Fi network name.' : null;
      case QrContentType.contact:
        if (empty(f['name']) && empty(f['phone']) && empty(f['email'])) {
          return 'Add at least a name, phone number or email.';
        }
        return null;
      case QrContentType.phone:
        return _sanitizePhone(f['phone'] ?? '').length < 3
            ? 'Please enter a valid phone number.'
            : null;
      case QrContentType.sms:
        return empty(f['phone'])
            ? 'Please enter the recipient phone number.'
            : null;
      case QrContentType.email:
        if (empty(f['email'])) return 'Please enter an email address.';
        return f['email']!.trim().contains('@')
            ? null
            : 'That email address is missing “@”.';
    }
  }
}
