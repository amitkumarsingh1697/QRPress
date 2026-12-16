import 'package:flutter/material.dart';

import '../models/qr_models.dart';
import '../services/storage_service.dart';
import 'create_qr_screen.dart';
import 'history_screen.dart';
import 'printers_screen.dart';

/// App shell: three tabs — Create, History, Printers.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  List<QrEntry> _history = const [];
  final ValueNotifier<QrEntry?> _reloadNotifier = ValueNotifier<QrEntry?>(null);

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final entries = await StorageService.loadHistory();
    if (!mounted) return;
    setState(() => _history = entries);
  }

  Future<void> _saveEntry(QrEntry entry) async {
    // De-duplicate identical payload + caption (e.g. print then share).
    final updated = [
      entry,
      for (final e in _history)
        if (!(e.payload == entry.payload && e.caption == entry.caption)) e,
    ];
    setState(() => _history = updated);
    await StorageService.saveHistory(updated);
  }

  Future<void> _deleteEntry(QrEntry entry) async {
    final updated = _history.where((e) => e.id != entry.id).toList();
    setState(() => _history = updated);
    await StorageService.saveHistory(updated);
  }

  void _openEntry(QrEntry entry) {
    _reloadNotifier.value = entry;
    setState(() => _index = 0);
  }

  @override
  void dispose() {
    _reloadNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('QRPress'),
        actions: [
          IconButton(
            tooltip: 'Printers',
            icon: const Icon(Icons.print_outlined),
            onPressed: () => setState(() => _index = 2),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          CreateQrScreen(
            onSaveEntry: _saveEntry,
            reloadNotifier: _reloadNotifier,
          ),
          HistoryScreen(
            entries: _history,
            onOpen: _openEntry,
            onDelete: _deleteEntry,
          ),
          const PrintersScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.qr_code_2_outlined),
            selectedIcon: Icon(Icons.qr_code_2),
            label: 'Create',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.print_outlined),
            selectedIcon: Icon(Icons.print),
            label: 'Printers',
          ),
        ],
      ),
    );
  }
}
