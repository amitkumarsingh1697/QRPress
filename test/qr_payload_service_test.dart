import 'package:flutter_test/flutter_test.dart';
import 'package:qrpress/models/qr_models.dart';
import 'package:qrpress/services/qr_payload_service.dart';

void main() {
  group('QrPayloadService.buildPayload', () {
    test('text passes through trimmed', () {
      expect(
        QrPayloadService.buildPayload(
            QrContentType.text, {'text': '  hello  '}),
        'hello',
      );
    });

    test('url gains https scheme when missing', () {
      expect(
        QrPayloadService.buildPayload(
            QrContentType.url, {'url': 'example.com/menu'}),
        'https://example.com/menu',
      );
      expect(
        QrPayloadService.buildPayload(
            QrContentType.url, {'url': 'http://example.com'}),
        'http://example.com',
      );
    });

    test('wifi escapes separators', () {
      expect(
        QrPayloadService.buildPayload(QrContentType.wifi, {
          'ssid': 'Home;Net',
          'password': 'p:ss',
          'hidden': 'false',
        }),
        r'WIFI:T:WPA;S:Home\;Net;P:p\:ss;H:false;;',
      );
    });

    test('wifi open network uses nopass', () {
      final payload = QrPayloadService.buildPayload(QrContentType.wifi, {
        'ssid': 'Cafe',
        'password': '',
        'hidden': 'true',
      });
      expect(payload, contains('T:nopass'));
      expect(payload, contains('H:true'));
    });

    test('phone sanitizes formatting characters', () {
      expect(
        QrPayloadService.buildPayload(
            QrContentType.phone, {'phone': '+91 98111-22222'}),
        'tel:+919811122222',
      );
    });

    test('sms includes message when present', () {
      expect(
        QrPayloadService.buildPayload(QrContentType.sms, {
          'phone': '+1 555 0100',
          'message': 'Running late',
        }),
        'SMSTO:+15550100:Running late',
      );
    });

    test('email encodes subject and body', () {
      final payload = QrPayloadService.buildPayload(QrContentType.email, {
        'email': 'a@b.com',
        'subject': 'Hi there',
        'body': 'Line 1',
      });
      expect(payload, startsWith('mailto:a@b.com?subject=Hi+there'));
      expect(payload, contains('body=Line+1'));
    });

    test('contact builds a vCard', () {
      final payload = QrPayloadService.buildPayload(QrContentType.contact, {
        'name': 'Asha Rao',
        'org': 'Acme',
        'phone': '+91 98000 00000',
        'email': 'asha@acme.test',
        'website': '',
      });
      expect(payload, contains('BEGIN:VCARD'));
      expect(payload, contains('FN:Asha Rao'));
      expect(payload, contains('ORG:Acme'));
      expect(payload, contains('END:VCARD'));
    });
  });

  group('QrPayloadService.validate', () {
    test('rejects empty text', () {
      expect(
        QrPayloadService.validate(QrContentType.text, {'text': '  '}),
        isNotNull,
      );
    });

    test('rejects url without a dot in the host', () {
      expect(
        QrPayloadService.validate(QrContentType.url, {'url': 'localhost'}),
        isNotNull,
      );
      expect(
        QrPayloadService.validate(QrContentType.url, {'url': 'example.com'}),
        isNull,
      );
    });

    test('rejects wifi without ssid', () {
      expect(
        QrPayloadService.validate(QrContentType.wifi, {'ssid': ''}),
        isNotNull,
      );
    });
  });
}
