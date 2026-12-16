import '../models/qr_models.dart';

/// One row of a batch job: a caption (label text) + the payload to encode.
class BatchItem {
  const BatchItem({required this.caption, required this.payload});

  final String caption;
  final String payload;

  QrContentType get inferredType =>
      (payload.startsWith('http://') || payload.startsWith('https://'))
          ? QrContentType.url
          : QrContentType.text;

  Map<String, String> get fields => inferredType == QrContentType.url
      ? {'url': payload}
      : {'text': payload};
}

/// Parses bulk input for batch label generation.
///
/// Accepted line formats (blank lines and `#` comments are skipped):
///  * `Caption | https://…`   — pipe separates label text from payload
///  * `Caption,https://…`     — CSV (first comma separates; handy for
///    pasting two spreadsheet columns)
///  * `https://…`             — payload only; caption = first 32 chars
abstract final class BatchService {
  static List<BatchItem> parse(String input) {
    final items = <BatchItem>[];
    for (final rawLine in input.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;

      String caption;
      String payload;
      if (line.contains('|')) {
        final parts = line.split('|');
        caption = parts.first.trim();
        payload = parts.sublist(1).join('|').trim();
      } else if (line.contains(',')) {
        final idx = line.indexOf(',');
        caption = line.substring(0, idx).trim();
        payload = line.substring(idx + 1).trim();
      } else {
        payload = line;
        caption = line.length > 32 ? '${line.substring(0, 32)}…' : line;
      }
      if (payload.isEmpty) continue;
      if (caption.isEmpty) caption = payload;
      items.add(BatchItem(caption: caption, payload: payload));
    }
    return items;
  }

  /// Split [items] into pages of [perPage] (for grid label sheets).
  static List<List<BatchItem>> chunk(List<BatchItem> items, int perPage) {
    if (perPage <= 0) return [items];
    final pages = <List<BatchItem>>[];
    for (var i = 0; i < items.length; i += perPage) {
      final end = i + perPage > items.length ? items.length : i + perPage;
      pages.add(items.sublist(i, end));
    }
    return pages.isEmpty ? [[]] : pages;
  }

  /// Sample retail batch, shown pre-filled in the Batch tab.
  static const sampleInput = '''
Denim Jacket 32 | https://yourstore.example/p/denim-32
Denim Jacket 34 | https://yourstore.example/p/denim-34
Cotton Tee M | https://yourstore.example/p/tee-m
Cotton Tee L | https://yourstore.example/p/tee-l
Running Shoes UK9 | https://yourstore.example/p/shoe-uk9
''';
}
