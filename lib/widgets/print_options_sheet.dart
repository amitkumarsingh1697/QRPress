import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/qr_models.dart';
import '../models/saas_models.dart';
import '../services/saas_store.dart';
import '../services/storage_service.dart';
import '../services/system_print_service.dart';
import '../services/thermal_printer_service.dart';

/// Bottom sheet that sends a generated QR code to a printer.
///
/// Three destinations:
///  * **System printer** — native AirPrint / Android print dialog (any
///    Wi-Fi, USB, Bluetooth or cloud printer the OS knows about), with
///    paper size and single/grid layouts.
///  * **Bluetooth thermal** — direct ESC/POS to a 58/80 mm BLE printer.
///  * **Wi-Fi thermal** — ESC/POS over a raw TCP socket (port 9100).
Future<void> showPrintOptions({
  required BuildContext context,
  required Uint8List systemPngBytes,
  required Uint8List thermalPngBytes,
  required String caption,
  required String payload,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => PrintOptionsSheet(
      systemPngBytes: systemPngBytes,
      thermalPngBytes: thermalPngBytes,
      caption: caption,
      payload: payload,
    ),
  );
}

class PrintOptionsSheet extends StatefulWidget {
  const PrintOptionsSheet({
    super.key,
    required this.systemPngBytes,
    required this.thermalPngBytes,
    required this.caption,
    required this.payload,
  });

  /// QR-only PNG (caption typeset by the PDF layout).
  final Uint8List systemPngBytes;

  /// QR + caption composite PNG (caption is part of the thermal raster).
  final Uint8List thermalPngBytes;
  final String caption;
  final String payload;

  @override
  State<PrintOptionsSheet> createState() => _PrintOptionsSheetState();
}

class _PrintOptionsSheetState extends State<PrintOptionsSheet> {
  PrintDestination _destination = PrintDestination.system;
  int _paperIndex = 0;
  PrintLayout _layout = PrintLayout.single;
  int _paperWidthMm = 80;

  List<DiscoveredPrinter> _devices = const [];
  DiscoveredPrinter? _selectedDevice;
  bool _scanning = false;
  StreamSubscription<List<DiscoveredPrinter>>? _scanSub;

  final _ipCtrl = TextEditingController();
  final _portCtrl = TextEditingController(text: '9100');

  bool _busy = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _loadSavedPrinter();
  }

  Future<void> _loadSavedPrinter() async {
    final saved = await StorageService.loadPrinter();
    if (!mounted) return;
    setState(() {
      _paperWidthMm = saved.paperWidthMm;
      if (saved.ip != null) _ipCtrl.text = saved.ip!;
      if (saved.port != 9100) _portCtrl.text = '${saved.port}';
      if (saved.bluetoothId != null) {
        _selectedDevice = DiscoveredPrinter(
          id: saved.bluetoothId!,
          name: saved.bluetoothName ?? 'Saved printer',
        );
      }
    });
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    _ipCtrl.dispose();
    _portCtrl.dispose();
    super.dispose();
  }

  Future<void> _startScan() async {
    setState(() {
      _scanning = true;
      _status = 'Scanning for Bluetooth printers…';
    });
    final ok = await ThermalPrinterService.ensureBluetoothPermissions();
    if (!ok) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _status = 'Bluetooth permission denied. Enable it in system settings.';
      });
      return;
    }
    await _scanSub?.cancel();
    _scanSub = ThermalPrinterService.scanDevices().listen(
      (devices) {
        if (!mounted) return;
        setState(() {
          _devices = devices;
          _status = devices.isEmpty
              ? 'Scanning… make sure the printer is on and in pairing range.'
              : 'Found ${devices.length} device(s). Tap one to select it.';
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _scanning = false;
          _status = 'Scan failed: $e';
        });
      },
      onDone: () {
        if (!mounted) return;
        setState(() {
          _scanning = false;
          _status ??= 'Scan finished.';
        });
      },
    );
  }

  Future<void> _print() async {
    setState(() {
      _busy = true;
      _status = 'Printing…';
    });
    try {
      switch (_destination) {
        case PrintDestination.system:
          await SystemPrintService.printViaSystem(
            qrPngBytes: widget.systemPngBytes,
            caption: widget.caption,
            payload: widget.payload,
            format: SystemPrintService.paperFormats[_paperIndex].$2,
            layout: _layout,
          );
          break;
        case PrintDestination.bluetooth:
          final device = _selectedDevice;
          if (device == null) {
            throw StateError('Select a Bluetooth printer first (tap Scan).');
          }
          final bytes = ThermalPrinterService.buildEscPos(
            widget.thermalPngBytes,
            paperWidthMm: _paperWidthMm,
          );
          await ThermalPrinterService.printViaBluetooth(device.id, bytes);
          await StorageService.savePrinter(
            SavedPrinter(
              bluetoothId: device.id,
              bluetoothName: device.name,
              paperWidthMm: _paperWidthMm,
            ),
          );
          break;
        case PrintDestination.wifi:
          final ip = _ipCtrl.text.trim();
          final port = int.tryParse(_portCtrl.text.trim()) ?? 9100;
          if (ip.isEmpty) throw StateError('Enter the printer IP address.');
          final bytes = ThermalPrinterService.buildEscPos(
            widget.thermalPngBytes,
            paperWidthMm: _paperWidthMm,
          );
          await ThermalPrinterService.printViaTcp(ip, port, bytes);
          await StorageService.savePrinter(
            SavedPrinter(ip: ip, port: port, paperWidthMm: _paperWidthMm),
          );
          break;
      }
      SaaSStore.instance.recordEvent(
        AnalyticsEventType.qrPrinted,
        metadata: {'destination': _destination.name},
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _destination == PrintDestination.system
                ? 'Print dialog finished — check your printer.'
                : 'Printed successfully.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = 'Printing failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: 20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Print QR code',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            SegmentedButton<PrintDestination>(
              segments: [
                for (final d in PrintDestination.values)
                  ButtonSegment(
                    value: d,
                    icon: Icon(d.icon, size: 18),
                    label: Text(
                      d.label.split(' ').first,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              selected: {_destination},
              onSelectionChanged: (s) =>
                  setState(() => _destination = s.first),
            ),
            const SizedBox(height: 16),
            if (_destination == PrintDestination.system) ...[
              Text('How it works',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              const Text(
                'Opens your phone’s native print dialog (AirPrint on iOS, '
                'system printers on Android). Pick any Wi-Fi, USB, Bluetooth '
                'or cloud printer — even “Save as PDF”.',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _paperIndex,
                decoration: const InputDecoration(
                  labelText: 'Paper size',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (var i = 0;
                      i < SystemPrintService.paperFormats.length;
                      i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(SystemPrintService.paperFormats[i].$1),
                    ),
                ],
                onChanged: (v) => setState(() => _paperIndex = v ?? 0),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<PrintLayout>(
                initialValue: _layout,
                decoration: const InputDecoration(
                  labelText: 'Layout',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final l in PrintLayout.values)
                    DropdownMenuItem(value: l, child: Text(l.label)),
                ],
                onChanged: (v) =>
                    setState(() => _layout = v ?? PrintLayout.single),
              ),
              const SizedBox(height: 8),
              const Text(
                'Grid layouts print several copies per page with cut guides '
                '— ideal for labels and handouts.',
              ),
            ],
            if (_destination == PrintDestination.bluetooth) ...[
              const Text(
                'Supports Bluetooth thermal label/receipt printers '
                '(58 mm / 80 mm, ESC/POS). Switch the printer on, tap Scan, '
                'then select it.',
              ),
              const SizedBox(height: 12),
              _paperWidthRow(),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _scanning || _busy ? null : _startScan,
                      icon: _scanning
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.bluetooth_searching),
                      label: Text(_scanning ? 'Scanning…' : 'Scan printers'),
                    ),
                  ),
                ],
              ),
              if (_selectedDevice != null)
                ListTile(
                  leading: const Icon(Icons.print, color: Colors.green),
                  title: Text(_selectedDevice!.name),
                  subtitle: const Text('Selected'),
                ),
              if (_devices.isNotEmpty)
                ..._devices.map(
                  (d) => ListTile(
                    leading: const Icon(Icons.bluetooth),
                    title: Text(d.name),
                    subtitle: Text(d.id),
                    trailing: _selectedDevice?.id == d.id
                        ? const Icon(Icons.check, color: Colors.green)
                        : null,
                    onTap: () => setState(() => _selectedDevice = d),
                  ),
                ),
            ],
            if (_destination == PrintDestination.wifi) ...[
              const Text(
                'For network thermal printers that accept raw ESC/POS on '
                'port 9100. The phone and printer must be on the same '
                'Wi-Fi network.',
              ),
              const SizedBox(height: 12),
              _paperWidthRow(),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _ipCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Printer IP address',
                        hintText: '192.168.1.50',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _portCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Port',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (_status != null) ...[
              const SizedBox(height: 12),
              Text(_status!,
                  style: TextStyle(
                    color: _status!.startsWith('Printing failed')
                        ? Colors.red
                        : null,
                  )),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _busy ? null : _print,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.print),
              label: Text(_busy ? 'Printing…' : 'Print'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _paperWidthRow() {
    return Row(
      children: [
        const Text('Paper width:'),
        const SizedBox(width: 12),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 58, label: Text('58 mm')),
            ButtonSegment(value: 80, label: Text('80 mm')),
          ],
          selected: {_paperWidthMm},
          onSelectionChanged: (s) => setState(() => _paperWidthMm = s.first),
        ),
      ],
    );
  }
}
