import 'dart:async';

import 'package:flutter/material.dart';

import '../models/qr_models.dart';
import '../services/qr_render_service.dart';
import '../services/storage_service.dart';
import '../services/thermal_printer_service.dart';

/// Screen 3: find and configure printers.
///
///  * Bluetooth thermal printers are discovered by scanning and remembered.
///  * Wi-Fi thermal printers are addressed by IP + port 9100.
///  * "System printers" need no setup here: they are chosen in the native
///    print dialog (see the Create tab's Print button).
class PrintersScreen extends StatefulWidget {
  const PrintersScreen({super.key});

  @override
  State<PrintersScreen> createState() => _PrintersScreenState();
}

class _PrintersScreenState extends State<PrintersScreen> {
  SavedPrinter _saved = const SavedPrinter();
  List<DiscoveredPrinter> _devices = const [];
  DiscoveredPrinter? _selected;
  bool _scanning = false;
  bool _busy = false;
  String? _message;

  final _ipCtrl = TextEditingController();
  final _portCtrl = TextEditingController(text: '9100');

  StreamSubscription<List<DiscoveredPrinter>>? _scanSub;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final saved = await StorageService.loadPrinter();
    if (!mounted) return;
    setState(() {
      _saved = saved;
      _ipCtrl.text = saved.ip ?? '';
      _portCtrl.text = '${saved.port}';
      if (saved.bluetoothId != null) {
        _selected = DiscoveredPrinter(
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

  Future<void> _save(SavedPrinter printer) async {
    _saved = printer;
    await StorageService.savePrinter(printer);
  }

  Future<void> _startScan() async {
    setState(() {
      _scanning = true;
      _message = 'Scanning for Bluetooth printers…';
    });
    final ok = await ThermalPrinterService.ensureBluetoothPermissions();
    if (!ok) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _message =
            'Bluetooth/location permission denied. Enable it in system settings, then scan again.';
      });
      return;
    }
    await _scanSub?.cancel();
    _scanSub = ThermalPrinterService.scanDevices().listen(
      (devices) {
        if (!mounted) return;
        setState(() {
          _devices = devices;
          _message = devices.isEmpty
              ? 'Scanning… switch the printer on and keep it nearby.'
              : 'Found ${devices.length} device(s). Tap one to select it.';
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _scanning = false;
          _message = 'Scan failed: $e';
        });
      },
      onDone: () {
        if (!mounted) return;
        setState(() => _scanning = false);
      },
    );
  }

  Future<void> _selectDevice(DiscoveredPrinter device) async {
    setState(() => _selected = device);
    await _save(_saved.copyWith(
      bluetoothId: device.id,
      bluetoothName: device.name,
      paperWidthMm: _saved.paperWidthMm,
    ));
    if (!mounted) return;
    setState(() => _message = 'Selected “${device.name}”. It will be '
        'remembered for the next print.');
  }

  Future<void> _saveWifi() async {
    final ip = _ipCtrl.text.trim();
    final port = int.tryParse(_portCtrl.text.trim()) ?? 9100;
    if (ip.isEmpty) {
      setState(() => _message = 'Enter the printer IP address first.');
      return;
    }
    await _save(_saved.copyWith(ip: ip, port: port));
    if (!mounted) return;
    setState(() => _message = 'Saved Wi-Fi printer $ip:$port.');
  }

  Future<void> _testPrintBluetooth() async {
    final device = _selected;
    if (device == null) {
      setState(() => _message = 'Scan and select a Bluetooth printer first.');
      return;
    }
    await _runTest((bytes) =>
        ThermalPrinterService.printViaBluetooth(device.id, bytes));
  }

  Future<void> _testPrintWifi() async {
    final ip = _ipCtrl.text.trim();
    final port = int.tryParse(_portCtrl.text.trim()) ?? 9100;
    if (ip.isEmpty) {
      setState(() => _message = 'Enter the printer IP address first.');
      return;
    }
    await _save(_saved.copyWith(ip: ip, port: port));
    await _runTest((bytes) => ThermalPrinterService.printViaTcp(ip, port, bytes));
  }

  Future<void> _runTest(Future<void> Function(List<int> bytes) send) async {
    setState(() {
      _busy = true;
      _message = 'Sending test page…';
    });
    try {
      final png = await QrRenderService.renderPng(
        payload: 'QRPress test print\n${DateTime.now()}',
        foreground: Colors.black,
        background: Colors.white,
        errorLevel: QrErrorLevel.m,
        caption: 'Test print',
        size: 768,
      );
      final bytes = ThermalPrinterService.buildEscPos(
        png,
        paperWidthMm: _saved.paperWidthMm,
      );
      await send(bytes);
      if (!mounted) return;
      setState(() => _message = 'Test page printed. Check the printer output.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _message = 'Test print failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.print),
                    SizedBox(width: 8),
                    Text('System printers (any printer)',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'No setup needed. Tap “Print QR code” on the Create tab '
                  'and choose System printer — your phone’s native dialog '
                  'lists every Wi-Fi, USB, Bluetooth and AirPrint printer it '
                  'knows, plus “Save as PDF”.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.bluetooth),
                    SizedBox(width: 8),
                    Text('Bluetooth thermal printer',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'For 58 mm / 80 mm ESC/POS label and receipt printers. '
                  'Switch the printer on, tap Scan, then select it.',
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text('Paper width:'),
                    const SizedBox(width: 12),
                    SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 58, label: Text('58 mm')),
                        ButtonSegment(value: 80, label: Text('80 mm')),
                      ],
                      selected: {_saved.paperWidthMm},
                      onSelectionChanged: (s) async {
                        setState(
                            () => _saved = _saved.copyWith(paperWidthMm: s.first));
                        await _save(_saved);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _scanning ? null : _startScan,
                  icon: _scanning
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.bluetooth_searching),
                  label: Text(_scanning ? 'Scanning…' : 'Scan for printers'),
                ),
                if (_selected != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading:
                        const Icon(Icons.print, color: Colors.green),
                    title: Text(_selected!.name),
                    subtitle: Text('Saved · ${_selected!.id}'),
                  ),
                ..._devices.map(
                  (d) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bluetooth),
                    title: Text(d.name),
                    subtitle: Text(d.id),
                    trailing: _selected?.id == d.id
                        ? const Icon(Icons.check, color: Colors.green)
                        : null,
                    onTap: () => _selectDevice(d),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _testPrintBluetooth,
                  icon: const Icon(Icons.receipt_long),
                  label: const Text('Print Bluetooth test page'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.wifi_tethering),
                    SizedBox(width: 8),
                    Text('Wi-Fi thermal printer',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'For network ESC/POS printers on the same Wi-Fi network '
                  '(raw socket, usually port 9100). Print the printer’s '
                  'network/ZPL config page to find its IP address.',
                ),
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
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saveWifi,
                      icon: const Icon(Icons.save),
                      label: const Text('Save'),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _testPrintWifi,
                      icon: const Icon(Icons.receipt_long),
                      label: const Text('Print Wi-Fi test page'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_busy) ...[
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ],
        if (_message != null) ...[
          const SizedBox(height: 16),
          Text(_message!),
        ],
        const SizedBox(height: 24),
        Text(
          'Last saved printer: ${_saved.describe()}',
          style: const TextStyle(color: Colors.grey),
        ),
      ],
    );
  }
}
