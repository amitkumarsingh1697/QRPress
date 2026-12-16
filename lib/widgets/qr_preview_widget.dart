import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/qr_models.dart';
import '../services/file_io.dart';

/// Whether [foreground] on [background] has enough contrast for a phone
/// camera to reliably scan the resulting code.
bool hasGoodContrast(Color foreground, Color background) {
  final fg = foreground.computeLuminance();
  final bg = background.computeLuminance();
  final ratio = (fg + 0.05) / (bg + 0.05);
  final contrast = ratio < 1 ? 1 / ratio : ratio;
  return contrast >= 3.0;
}

/// Live preview of the QR code being created.
///
/// Two nested [RepaintBoundary]s are exposed via [outerKey] / [innerKey]:
///  * [outerKey] captures QR + caption (used for Share / Save PNG, and for
///    thermal printing, where the caption is burned into the raster), and
///  * [innerKey] captures the QR alone (used for the PDF print layouts,
///    which add their own typographic caption).
class QrPreviewCard extends StatelessWidget {
  const QrPreviewCard({
    super.key,
    required this.payload,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.errorLevel,
    required this.caption,
    required this.qrSize,
    this.logoImage,
    this.outerKey,
    this.innerKey,
  });

  final String payload;
  final Color foregroundColor;
  final Color backgroundColor;
  final QrErrorLevel errorLevel;
  final String caption;
  final double qrSize;

  /// Embedded centre logo (from picked bytes or a saved file).
  final ImageProvider? logoImage;
  final GlobalKey? outerKey;
  final GlobalKey? innerKey;

  @override
  Widget build(BuildContext context) {
    final showCaption = caption.trim().isNotEmpty;
    return RepaintBoundary(
      key: outerKey,
      child: Container(
        color: backgroundColor,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              key: innerKey,
              child: Container(
                color: backgroundColor,
                padding: const EdgeInsets.all(8),
                child: payload.isEmpty
                    ? _placeholder()
                    : QrImageView(
                        data: payload,
                        version: QrVersions.auto,
                        errorCorrectionLevel: errorLevel.qrValue,
                        size: qrSize,
                        padding: const EdgeInsets.all(12),
                        backgroundColor: backgroundColor,
                        eyeStyle: QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: foregroundColor,
                        ),
                        dataModuleStyle: QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: foregroundColor,
                        ),
                        embeddedImage: logoImage,
                        embeddedImageStyle: logoImage == null
                            ? null
                            : QrEmbeddedImageStyle(
                                size: Size(qrSize * 0.22, qrSize * 0.22),
                              ),
                      ),
              ),
            ),
            if (showCaption) ...[
              const SizedBox(height: 10),
              Text(
                caption.trim(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: foregroundColor,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => SizedBox(
        width: qrSize,
        height: qrSize,
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.qr_code_2, size: 64, color: Colors.black26),
            SizedBox(height: 8),
            Text(
              'Your QR code\nwill appear here',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black38),
            ),
          ],
        ),
      );
}

/// Small QR thumbnail used in the history list.
class QrThumbnail extends StatelessWidget {
  const QrThumbnail({super.key, required this.entry, this.size = 56});

  final QrEntry entry;
  final double size;

  @override
  Widget build(BuildContext context) {
    final logoBytes = readFileBytes(entry.logoPath);
    final logoFile = logoBytes == null ? null : MemoryImage(logoBytes);
    return Container(
      padding: const EdgeInsets.all(4),
      color: Color(entry.backgroundColor),
      child: QrImageView(
        data: entry.payload,
        version: QrVersions.auto,
        errorCorrectionLevel: entry.errorLevel.qrValue,
        size: size,
        padding: EdgeInsets.zero,
        backgroundColor: Color(entry.backgroundColor),
        eyeStyle: QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: Color(entry.foregroundColor),
        ),
        dataModuleStyle: QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: Color(entry.foregroundColor),
        ),
        embeddedImage: logoFile,
        embeddedImageStyle: logoFile == null
            ? null
            : QrEmbeddedImageStyle(size: Size(size * 0.22, size * 0.22)),
      ),
    );
  }
}
