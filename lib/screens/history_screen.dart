import 'package:flutter/material.dart';

import '../models/qr_models.dart';
import '../services/file_io.dart';
import '../services/qr_render_service.dart';
import '../widgets/design_widgets.dart';
import '../widgets/print_options_sheet.dart';
import '../widgets/qr_preview_widget.dart';

/// Screen 2: previously created QR codes. Tap one to edit it in the
/// Create tab, print it again, or delete it.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({
    super.key,
    required this.entries,
    required this.onOpen,
    required this.onDelete,
  });

  final List<QrEntry> entries;
  final ValueChanged<QrEntry> onOpen;
  final ValueChanged<QrEntry> onDelete;

  Future<void> _printEntry(BuildContext context, QrEntry entry) async {
    final logoFile = readFileBytes(entry.logoPath);
    final systemBytes = await QrRenderService.renderPng(
      payload: entry.payload,
      foreground: Color(entry.foregroundColor),
      background: Color(entry.backgroundColor),
      errorLevel: entry.errorLevel,
      logoBytes: logoFile,
      size: 1024,
    );
    final thermalBytes = await QrRenderService.renderPng(
      payload: entry.payload,
      foreground: Color(entry.foregroundColor),
      background: Color(entry.backgroundColor),
      errorLevel: entry.errorLevel,
      logoBytes: logoFile,
      caption: entry.caption,
      size: 1024,
    );
    if (!context.mounted) return;
    await showPrintOptions(
      context: context,
      systemPngBytes: systemBytes,
      thermalPngBytes: thermalBytes,
      caption: entry.caption,
      payload: entry.payload,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QrPressLogo(size: 72),
              SizedBox(height: 16),
              Text(
                'No QR codes yet',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 8),
              Text(
                'Codes you create, save, share or print will appear here.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    String fmt(DateTime d) {
      final months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      final hh = d.hour.toString().padLeft(2, '0');
      final mm = d.minute.toString().padLeft(2, '0');
      return '${d.day} ${months[d.month - 1]} ${d.year} · $hh:$mm';
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: entries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final subtitleText = entry.caption.isNotEmpty
            ? entry.caption
            : entry.payload.split('\n').first;
        return Card(
          child: ListTile(
            leading: QrThumbnail(entry: entry),
            title: Text(
              subtitleText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${entry.type.label} · ${fmt(entry.createdAt)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Print again',
                  icon: const Icon(Icons.print_outlined),
                  onPressed: () => _printEntry(context, entry),
                ),
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => onDelete(entry),
                ),
              ],
            ),
            onTap: () => onOpen(entry),
          ),
        );
      },
    );
  }
}
