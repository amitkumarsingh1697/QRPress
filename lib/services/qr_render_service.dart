import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/qr_models.dart';

/// Renders a QR code to PNG bytes without needing a widget on screen.
///
/// Used by the History and Printers tabs, which print entries that were not
/// generated in the Create tab (so there is no [RepaintBoundary] to capture).
class QrRenderService {
  QrRenderService._();

  static Future<Uint8List> renderPng({
    required String payload,
    required Color foreground,
    required Color background,
    required QrErrorLevel errorLevel,
    Uint8List? logoBytes,
    String caption = '',
    int size = 1024,
  }) async {
    final hasCaption = caption.trim().isNotEmpty;
    final captionHeight = hasCaption ? (size * 0.16).round() : 0;
    final width = size;
    final height = size + captionHeight;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = background,
    );

    final painter = QrPainter(
      data: payload,
      version: QrVersions.auto,
      gapless: false,
      errorCorrectionLevel: errorLevel.qrValue,
      eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: foreground),
      dataModuleStyle: QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: foreground,
      ),
    );
    // Quiet zone: QR standards require a light margin around the code.
    final quiet = size * 0.05;
    canvas.save();
    canvas.translate(quiet, quiet);
    painter.paint(canvas, Size(size - quiet * 2, size - quiet * 2));
    canvas.restore();

    if (logoBytes != null) {
      final codec = await ui.instantiateImageCodec(logoBytes);
      final frame = await codec.getNextFrame();
      final logoSize = size * 0.2;
      final left = (size - logoSize) / 2;
      final top = (size - logoSize) / 2;
      final rect = Rect.fromLTWH(left, top, logoSize, logoSize);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(size * 0.015),
          Radius.circular(size * 0.02),
        ),
        Paint()..color = background,
      );
      canvas.drawImageRect(
        frame.image,
        Rect.fromLTWH(
          0,
          0,
          frame.image.width.toDouble(),
          frame.image.height.toDouble(),
        ),
        rect,
        Paint(),
      );
    }

    if (hasCaption) {
      final textPainter = TextPainter(
        text: TextSpan(
          text: caption.trim(),
          style: TextStyle(
            color: foreground,
            fontSize: size * 0.055,
            fontWeight: FontWeight.w600,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size * 0.9);
      textPainter.paint(
        canvas,
        Offset(
          (width - textPainter.width) / 2,
          size + (captionHeight - textPainter.height) / 2,
        ),
      );
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  /// Convenience used for history entries.
  static Future<Uint8List> renderEntry(QrEntry entry, {int size = 1024}) {
    return renderPng(
      payload: entry.payload,
      foreground: Color(entry.foregroundColor),
      background: Color(entry.backgroundColor),
      errorLevel: entry.errorLevel,
      caption: entry.caption,
      size: size,
    );
  }
}
