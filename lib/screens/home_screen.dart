import 'package:flutter/material.dart';

import '../models/qr_models.dart';
import '../services/saas_store.dart';
import '../services/storage_service.dart';
import 'batch_screen.dart';
import 'create_qr_screen.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'workspace_screen.dart';

/// App shell (SaaS edition): Create · Batch · History · Dashboard ·
/// Workspace. All tabs are scoped to the active workspace.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _store = SaaSStore.instance;

  int _index = 0;
  List<QrEntry> _history = const [];
  final ValueNotifier<QrEntry?> _reloadNotifier = ValueNotifier<QrEntry?>(null);

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStoreChanged);
    _init();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _init() async {
    await _store.init();
    final entries = await StorageService.loadHistory();
    if (!mounted) return;
    // One-time migration of pre-SaaS history into usage analytics.
    _store.importHistoryEvents(entries);
    setState(() => _history = entries);
  }

  List<QrEntry> get _activeEntries => _history
      .where((e) => e.workspaceId == _store.activeWorkspace.id)
      .toList();

  bool _sameAsset(QrEntry a, QrEntry b) =>
      a.workspaceId == b.workspaceId &&
      a.payload == b.payload &&
      a.caption == b.caption;

  Future<void> _saveEntry(QrEntry entry) async {
    final updated = [
      entry,
      for (final e in _history)
        if (!_sameAsset(e, entry)) e,
    ];
    setState(() => _history = updated);
    await StorageService.saveHistory(updated);
  }

  Future<void> _saveEntries(List<QrEntry> entries) async {
    var updated = _history;
    for (final entry in entries) {
      updated = [
        entry,
        for (final e in updated)
          if (!_sameAsset(e, entry)) e,
      ];
    }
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
    _store.removeListener(_onStoreChanged);
    _reloadNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ws = _store.isLoaded ? _store.activeWorkspace : null;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('QRPress'),
            if (ws != null)
              Text(
                '${ws.name} · ${ws.plan.label}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Switch workspace',
            icon: const Icon(Icons.swap_horiz),
            onPressed: () => showWorkspaceSwitcher(context),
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
          BatchScreen(onSaveEntries: _saveEntries),
          HistoryScreen(
            entries: _activeEntries,
            onOpen: _openEntry,
            onDelete: _deleteEntry,
          ),
          DashboardScreen(
            workspaceEntries: _activeEntries,
            onOpenWorkspace: () => setState(() => _index = 4),
          ),
          WorkspaceScreen(
            key: ValueKey(ws?.id ?? 'loading'),
            workspaceEntries: _activeEntries,
          ),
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
            icon: Icon(Icons.layers_outlined),
            selectedIcon: Icon(Icons.layers),
            label: 'Batch',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Insights',
          ),
          NavigationDestination(
            icon: Icon(Icons.business_outlined),
            selectedIcon: Icon(Icons.business),
            label: 'Workspace',
          ),
        ],
      ),
    );
  }
}
