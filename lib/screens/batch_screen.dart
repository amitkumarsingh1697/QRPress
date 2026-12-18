import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/qr_models.dart';
import '../models/saas_models.dart';
import '../services/batch_service.dart';
import '../services/qr_render_service.dart';
import '../services/saas_store.dart';
import '../services/storage_service.dart';
import '../services/system_print_service.dart';
import '../services/thermal_printer_service.dart';
import '../services/template_service.dart';
import '../widgets/design_widgets.dart';
import '../widgets/upgrade_dialog.dart';

/// Batch label generation for retail: paste/upload a list, preview every
/// label, then print the whole run as a label sheet (system printers) or
/// as sequential thermal labels (saved Bluetooth/Wi-Fi printer).
class BatchScreen extends StatefulWidget {
  const BatchScreen({super.key, required this.onSaveEntries});

  final Future<void> Function(List<QrEntry> entries) onSaveEntries;

  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> {
  final _store = SaaSStore.instance;
  final _inputCtrl = TextEditingController(text: BatchService.sampleInput);

  String _templateId = 'product-label';
  PrintLayout _layout = PrintLayout.grid2x3;
  int _paperIndex = 0;
  bool _busy = false;
  String? _busyLabel;
  List<QrEntry>? _generated;

  QrTemplate get _template =>
      TemplateService.byId(_templateId) ?? TemplateService.templates.first;

  List<BatchItem> get _items => BatchService.parse(_inputCtrl.text);

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<List<QrEntry>?> _generate() async {
    final items = _items;
    final ws = _store.activeWorkspace;
    if (items.isEmpty) {
      _snack('Add at least one label line first.');
      return null;
    }
    if (!_store.canBatch(ws.id, items.length)) {
      await showUpgradeDialog(
        context,
        feature: 'Larger batches',
        detail: 'The ${ws.plan.label} plan allows '
            '${ws.limits.batchRowsPerJob} labels per batch job. This list '
            'has ${items.length}.',
      );
      return null;
    }
    if (!_store.canCreateMore(ws.id)) {
      await showUpgradeDialog(
        context,
        feature: 'More QR codes',
        detail: 'This workspace reached its monthly creation limit '
            '(${ws.limits.monthlyCreations}).',
      );
      return null;
    }
    final t = _template;
    final now = DateTime.now();
    final entries = [
      for (var i = 0; i < items.length; i++)
        QrEntry(
          id: '${QrEntry.newId()}_$i',
          type: items[i].inferredType,
          payload: items[i].payload,
          fields: items[i].fields,
          caption: items[i].caption,
          foregroundColor: t.foregroundColor.toARGB32(),
          backgroundColor: t.backgroundColor.toARGB32(),
          errorLevel: t.errorLevel,
          createdAt: now,
          workspaceId: ws.id,
        ),
    ];
    await widget.onSaveEntries(entries);
    _store.recordEvent(
      AnalyticsEventType.batchCreated,
      workspaceId: ws.id,
      metadata: {'count': '${items.length}', 'template': t.id},
    );
    setState(() => _generated = entries);
    return entries;
  }

  Future<List<({Uint8List pngBytes, String caption, String payload})>>
      _renderEntries(List<QrEntry> entries) async {
    final rendered =
        <({Uint8List pngBytes, String caption, String payload})>[];
    for (final e in entries) {
      final bytes = await QrRenderService.renderEntry(e, size: 768);
      rendered.add((pngBytes: bytes, caption: e.caption, payload: e.payload));
    }
    return rendered;
  }

  Future<void> _printSheet() async {
    final entries = _generated ?? await _generate();
    if (entries == null || !mounted) return;
    setState(() {
      _busy = true;
      _busyLabel = 'Preparing label sheet…';
    });
    try {
      final rendered = await _renderEntries(entries);
      await SystemPrintService.printBatchViaSystem(
        items: rendered,
        format: SystemPrintService.paperFormats[_paperIndex].$2,
        layout: _layout,
      );
      _store.recordEvent(
        AnalyticsEventType.qrPrinted,
        metadata: {'destination': 'system', 'count': '${entries.length}'},
      );
      _snack('Label sheet sent to the print dialog.');
    } catch (e) {
      _snack('Batch print failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
      }
    }
  }

  Future<void> _printThermal() async {
    final entries = _generated ?? await _generate();
    if (entries == null || !mounted) return;
    final saved = await StorageService.loadPrinter();
    final hasBt = saved.bluetoothId != null;
    final hasWifi = saved.ip != null;
    if (!hasBt && !hasWifi) {
      _snack('No thermal printer saved yet — open Workspace → Printers, '
          'scan/select a Bluetooth printer or add a Wi-Fi printer IP.');
      return;
    }
    setState(() {
      _busy = true;
      _busyLabel = 'Printing thermal labels…';
    });
    try {
      var done = 0;
      for (final e in entries) {
        final png = await QrRenderService.renderEntry(e, size: 768);
        final bytes = ThermalPrinterService.buildEscPos(
          png,
          paperWidthMm: saved.paperWidthMm,
        );
        if (hasBt) {
          await ThermalPrinterService.printViaBluetooth(
              saved.bluetoothId!, bytes);
        } else {
          await ThermalPrinterService.printViaTcp(
              saved.ip!, saved.port, bytes);
        }
        done++;
        if (mounted) {
          setState(() => _busyLabel =
              'Printing label $done of ${entries.length}…');
        }
      }
      _store.recordEvent(
        AnalyticsEventType.qrPrinted,
        metadata: {
          'destination': hasBt ? 'bluetooth' : 'wifi',
          'count': '${entries.length}',
        },
      );
      _snack('Printed ${entries.length} thermal labels.');
    } catch (e) {
      _snack('Thermal batch print failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final ws = _store.activeWorkspace;
        final items = _items;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Batch labels for ${ws.name}',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'One label per line: `Caption | payload`, CSV '
                '`Caption,payload`, or payload only. '
                'Plan limit: ${ws.limits.batchRowsPerJob} per job.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _inputCtrl,
                maxLines: 8,
                onChanged: (_) => setState(() => _generated = null),
                decoration: const InputDecoration(
                  labelText: 'Labels (one per line)',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 8),
              Text('${items.length} label(s) parsed'
                  '${items.length > ws.limits.batchRowsPerJob ? ' — over plan limit, upgrade to print all' : ''}'),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _templateId,
                decoration: const InputDecoration(
                  labelText: 'Label style (template)',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final t in TemplateService.templates)
                    DropdownMenuItem(
                      value: t.id,
                      child: Text(
                          '${t.name}${t.isPremium ? ' · ${t.requiredTier.label}' : ''}'),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _templateId = v ?? _templateId;
                  _generated = null;
                }),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<PrintLayout>(
                      initialValue: _layout,
                      decoration: const InputDecoration(
                        labelText: 'Sheet layout',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        for (final l in PrintLayout.values)
                          DropdownMenuItem(value: l, child: Text(l.label)),
                      ],
                      onChanged: (v) =>
                          setState(() => _layout = v ?? PrintLayout.grid2x3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _paperIndex,
                      decoration: const InputDecoration(
                        labelText: 'Paper',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        for (var i = 0;
                            i < SystemPrintService.paperFormats.length;
                            i++)
                          DropdownMenuItem(
                            value: i,
                            child:
                                Text(SystemPrintService.paperFormats[i].$1),
                          ),
                      ],
                      onChanged: (v) =>
                          setState(() => _paperIndex = v ?? 0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_busy) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                Text(_busyLabel ?? 'Working…'),
                const SizedBox(height: 12),
              ],
              GradientButton(
                label: 'Generate & save labels',
                icon: Icons.qr_code_2,
                onPressed: _busy ? null : _generateLabelsOnly,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _printSheet,
                      icon: const Icon(Icons.print),
                      label: const Text('Print label sheet'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _printThermal,
                      icon: const Icon(Icons.receipt_long),
                      label: const Text('Thermal labels'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (items.isNotEmpty) ...[
                const Text('Preview',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                ...items.take(30).map(
                      (item) => Card(
                        child: ListTile(
                          leading: const Icon(Icons.label_outline),
                          title: Text(item.caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          subtitle: Text(item.payload,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                if (items.length > 30)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('…and ${items.length - 30} more'),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _generateLabelsOnly() async {
    final entries = await _generate();
    if (!mounted || entries == null) return;
    _snack('Saved ${entries.length} labels to ${(_store.activeWorkspace.name)} history.');
  }
}
