import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../models/qr_models.dart';
import '../models/saas_models.dart';
import '../services/auth_service.dart';
import '../services/saas_store.dart';
import '../theme/app_theme.dart';
import '../widgets/design_widgets.dart';
import '../widgets/upgrade_dialog.dart';
import 'admin_screen.dart';
import 'printers_screen.dart';

const _industries = ['Retail', 'Restaurant', 'Events', 'Logistics', 'Office', 'Other'];

const _brandSwatches = <(String, int)>[
  ('Teal', 0xFF0F766E),
  ('Navy', 0xFF0B2C4A),
  ('Black', 0xFF000000),
  ('Forest', 0xFF14532D),
  ('Maroon', 0xFF7F1D1D),
  ('Purple', 0xFF4C1D95),
];

/// Workspace switcher sheet (AppBar / dashboard entry point).
Future<void> showWorkspaceSwitcher(BuildContext context) {
  final store = SaaSStore.instance;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => ListenableBuilder(
      listenable: store,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Switch workspace',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final ws in store.workspaces)
              ListTile(
                leading: CircleAvatar(
                  child: Text(ws.name.isEmpty ? '?' : ws.name[0].toUpperCase()),
                ),
                title: Text(ws.name),
                subtitle: Text('${ws.industry} · ${ws.plan.label} plan'),
                trailing: ws.id == store.activeWorkspace.id
                    ? const Icon(Icons.check, color: Colors.green)
                    : null,
                onTap: () {
                  store.switchWorkspace(ws.id);
                  Navigator.of(ctx).pop();
                },
              ),
            const Divider(),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await _createWorkspaceDialog(context);
              },
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Create workspace'),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _createWorkspaceDialog(BuildContext context) async {
  final store = SaaSStore.instance;
  if (!store.canCreateWorkspace()) {
    await showUpgradeDialog(
      context,
      feature: 'More workspaces',
      detail: 'Your ${store.activePlan.label} plan allows '
          '${store.activeLimits.maxWorkspaces} workspaces. Upgrade to run '
          'more branches/stores as separate workspaces.',
    );
    return;
  }
  final nameCtrl = TextEditingController();
  String industry = 'Retail';
  final created = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: const Text('New workspace'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Workspace name',
                hintText: 'e.g. Flagship Store — MG Road',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: industry,
              decoration: const InputDecoration(
                labelText: 'Industry',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final i in _industries)
                  DropdownMenuItem(value: i, child: Text(i)),
              ],
              onChanged: (v) => setLocal(() => industry = v ?? 'Retail'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Create')),
        ],
      ),
    ),
  );
  if (created == true && context.mounted) {
    store.createWorkspace(nameCtrl.text, industry);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Workspace "${store.activeWorkspace.name}" created')),
    );
  }
  nameCtrl.dispose();
}

/// Workspace hub: profile & brand, team, subscription, API/webhooks,
/// printers and data export. State is keyed by workspace id from
/// HomeScreen so controllers always match the active workspace.
class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({
    super.key,
    required this.workspaceEntries,
    this.allEntries,
  });

  final List<QrEntry> workspaceEntries;

  /// Every workspace's entries (admin console aggregate views).
  final List<QrEntry>? allEntries;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  final _store = SaaSStore.instance;
  final _auth = AuthService.instance;

  late final TextEditingController _nameCtrl;
  late final TextEditingController _brandNameCtrl;
  late final TextEditingController _brandWebsiteCtrl;
  late final TextEditingController _inviteEmailCtrl;
  late final TextEditingController _webhookCtrl;
  late final TextEditingController _apiLabelCtrl;

  String _industry = 'Retail';
  bool _showAdmin = false;
  WorkspaceRole _inviteRole = WorkspaceRole.designer;
  int _brandPrimary = 0xFF0F766E;
  int _brandFg = 0xFF000000;
  int _brandBg = 0xFFFFFFFF;

  @override
  void initState() {
    super.initState();
    final ws = _store.activeWorkspace;
    final brand = _store.activeBrand;
    _nameCtrl = TextEditingController(text: ws.name);
    _industry = ws.industry;
    _brandNameCtrl = TextEditingController(text: brand.name);
    _brandWebsiteCtrl = TextEditingController(text: brand.website);
    _brandPrimary = brand.primaryColor;
    _brandFg = brand.foregroundColor;
    _brandBg = brand.backgroundColor;
    _inviteEmailCtrl = TextEditingController();
    _webhookCtrl = TextEditingController(text: _store.webhookOf(ws.id));
    _apiLabelCtrl = TextEditingController();
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl, _brandNameCtrl, _brandWebsiteCtrl,
      _inviteEmailCtrl, _webhookCtrl, _apiLabelCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final ws = _store.activeWorkspace;
        final limits = ws.limits;
        // Inline (not a pushed route): keeps the console in the same
        // MediaQuery subtree as the tabs and avoids route-transition
        // text-rendering glitches seen on Flutter web.
        if (_showAdmin) {
          return AdminScreen(
            allEntries: widget.allEntries ?? widget.workspaceEntries,
            onBack: () => setState(() => _showAdmin = false),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ListenableBuilder(
              listenable: _auth,
              builder: (context, _) {
                final user = _auth.currentUser;
                if (user == null) return const SizedBox.shrink();
                return PremiumCard(
                  gradientBorder: true,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      GradientIconTile(
                        icon: user.isAdmin
                            ? Icons.admin_panel_settings_outlined
                            : Icons.person_outline,
                        gradient: user.isAdmin
                            ? AppColors.accentGradient
                            : AppColors.primaryGradient,
                        size: 48,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user.displayName,
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700)),
                            Text(
                              user.email.isNotEmpty
                                  ? user.email
                                  : (user.username ?? ''),
                              style: const TextStyle(color: Colors.grey),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: [
                                if (user.isAdmin)
                                  const Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text('ADMIN',
                                        style: TextStyle(fontSize: 10)),
                                  ),
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                      '${_store.activePlan.label} plan'),
                                ),
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(_auth.isSupabaseMode
                                      ? 'Supabase'
                                      : 'Local account'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _auth.logout(),
                        icon: const Icon(Icons.logout, size: 18),
                        label: const Text('Sign out'),
                      ),
                    ],
                  ),
                );
              },
            ),
            // RBAC-gated entry: rendered ONLY when the authenticated
            // credential carries the admin role. Regular users never
            // see it; AdminScreen re-checks the role on open.
            ListenableBuilder(
              listenable: _auth,
              builder: (context, _) {
                if (_auth.currentRole != AuthRole.admin) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: PremiumCard(
                    gradientBorder: true,
                    padding: const EdgeInsets.all(8),
                    child: ListTile(
                      leading: const GradientIconTile(
                        icon: Icons.admin_panel_settings_outlined,
                        gradient: AppColors.accentGradient,
                        size: 46,
                      ),
                      title: const Text('Admin console',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text(
                          'Users, Free vs Paid plans, workspaces & activity · Administrators only'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => setState(() => _showAdmin = true),
                    ),
                  ),
                );
              },
            ),
            _sectionTitle('Workspace'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Workspace name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _industries.contains(_industry)
                          ? _industry
                          : 'Other',
                      decoration: const InputDecoration(
                        labelText: 'Industry',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final i in _industries)
                          DropdownMenuItem(value: i, child: Text(i)),
                      ],
                      onChanged: (v) => setState(() => _industry = v ?? 'Retail'),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        _store.renameWorkspace(ws.id, _nameCtrl.text, _industry);
                        _snack('Workspace saved');
                      },
                      child: const Text('Save workspace'),
                    ),
                    const Divider(height: 28),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.print_outlined),
                      title: const Text('Printers'),
                      subtitle:
                          const Text('Bluetooth & Wi-Fi thermal printer setup'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const PrintersScreen()),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _sectionTitle('Brand profile ${limits.brandProfile ? '' : '(Pro)'}'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _brandNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Brand name (caption prefix)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _brandWebsiteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Website',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('Primary colour',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    _swatches(_brandPrimary,
                        (c) => setState(() => _brandPrimary = c)),
                    const SizedBox(height: 12),
                    const Text('QR colours',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    _swatches(_brandFg, (c) => setState(() => _brandFg = c)),
                    const SizedBox(height: 8),
                    _swatches(_brandBg, (c) => setState(() => _brandBg = c)),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () async {
                        if (!limits.brandProfile) {
                          await showUpgradeDialog(context,
                              feature: 'Brand profiles');
                          return;
                        }
                        _store.saveBrand(
                          ws.id,
                          BrandProfile(
                            name: _brandNameCtrl.text.trim(),
                            website: _brandWebsiteCtrl.text.trim(),
                            primaryColor: _brandPrimary,
                            foregroundColor: _brandFg,
                            backgroundColor: _brandBg,
                          ),
                        );
                        _snack('Brand profile saved — apply it from any '
                            'QR screen under Customise.');
                      },
                      child: const Text('Save brand profile'),
                    ),
                  ],
                ),
              ),
            ),
            _sectionTitle('Team · ${_store.activeMembers.length}/${limits.seats} seats'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final m in _store.activeMembers)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          child: Text(m.name.isEmpty
                              ? '?'
                              : m.name[0].toUpperCase()),
                        ),
                        title: Text(m.name),
                        subtitle: Text(
                            '${m.email}${m.status == 'invited' ? ' · invite pending' : ''}'),
                        trailing: m.role == WorkspaceRole.owner
                            ? const Chip(label: Text('Owner'))
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  DropdownButton<WorkspaceRole>(
                                    value: m.role,
                                    underline: const SizedBox(),
                                    items: [
                                      for (final r in WorkspaceRole.values)
                                        if (r != WorkspaceRole.owner)
                                          DropdownMenuItem(
                                              value: r, child: Text(r.label)),
                                    ],
                                    onChanged: (role) {
                                      if (role != null) {
                                        _store.setMemberRole(ws.id, m.id, role);
                                      }
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () =>
                                        _store.removeMember(ws.id, m.id),
                                  ),
                                ],
                              ),
                      ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _inviteEmailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Invite by email',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<WorkspaceRole>(
                            initialValue: _inviteRole,
                            decoration: const InputDecoration(
                              labelText: 'Role',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: [
                              for (final r in WorkspaceRole.values)
                                if (r != WorkspaceRole.owner)
                                  DropdownMenuItem(
                                      value: r, child: Text(r.label)),
                            ],
                            onChanged: (v) =>
                                setState(() => _inviteRole = v ?? WorkspaceRole.designer),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () async {
                            if (!_store.canAddMember(ws.id)) {
                              await showUpgradeDialog(context,
                                  feature: 'More team seats',
                                  detail: 'The ${ws.plan.label} plan includes '
                                      '${limits.seats} seat(s). Upgrade for a '
                                      'bigger team.');
                              return;
                            }
                            _store.inviteMember(
                                ws.id, _inviteEmailCtrl.text, _inviteRole);
                            _inviteEmailCtrl.clear();
                            _snack('Invite recorded (sent once cloud '
                                'identity is connected)');
                          },
                          child: const Text('Invite'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            _sectionTitle('Subscription'),
            for (final tier in PlanTier.values) _planCard(context, ws, tier),
            _sectionTitle('API & webhooks ${limits.apiAccess ? '' : '(Team)'}'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: limits.apiAccess
                    ? _apiSection(ws)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                              'Programmatic access for your POS/ERP: generate '
                              'QR codes via API and receive print/creation '
                              'webhooks. Available on Team.'),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => showUpgradeDialog(context,
                                feature: 'API & webhooks'),
                            icon: const Icon(Icons.lock_outline),
                            label: const Text('Unlock with Team'),
                          ),
                        ],
                      ),
              ),
            ),
            _sectionTitle('Data'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.download_outlined),
                    title: const Text('Export workspace backup (JSON)'),
                    subtitle: const Text('QR assets, team, brand and usage events'),
                    onTap: () async {
                      final json =
                          _store.exportWorkspaceJson(ws.id, widget.workspaceEntries);
                      await Share.shareXFiles([
                        XFile.fromData(utf8.encode(json),
                            name: 'qrpress-backup.json',
                            mimeType: 'application/json'),
                      ], subject: 'QRPress workspace backup');
                    },
                  ),
                  if (_store.workspaces.length > 1)
                    ListTile(
                      leading: const Icon(Icons.delete_outline,
                          color: Colors.red),
                      title: const Text('Delete this workspace',
                          style: TextStyle(color: Colors.red)),
                      onTap: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text('Delete "${ws.name}"?'),
                            content: const Text(
                                'Its team, brand, API keys and usage events '
                                'will be removed from this device.'),
                            actions: [
                              TextButton(
                                  onPressed: () =>
                                      Navigator.of(ctx).pop(false),
                                  child: const Text('Cancel')),
                              FilledButton(
                                  onPressed: () =>
                                      Navigator.of(ctx).pop(true),
                                  child: const Text('Delete')),
                            ],
                          ),
                        );
                        if (ok == true && context.mounted) {
                          _store.deleteWorkspace(ws.id);
                          _snack('Workspace deleted');
                        }
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  Widget _apiSection(Workspace ws) {
    final keys = _store.apiKeysOf(ws.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('API keys',
            style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        if (keys.isEmpty)
          const Text('No keys yet. Create one for your POS/ERP integration.')
        else
          for (final k in keys)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.key_outlined),
              title: Text(k.label),
              subtitle: Text('${k.keyPrefix}… · created ${_fmtDate(k.createdAt)}'),
              trailing: IconButton(
                tooltip: 'Revoke',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _store.revokeApiKey(ws.id, k.id),
              ),
            ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _apiLabelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Key label',
                  hintText: 'POS counter 1',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () async {
                final record =
                    _store.generateApiKey(ws.id, _apiLabelCtrl.text);
                _apiLabelCtrl.clear();
                if (!mounted) return;
                await showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('New API key'),
                    content: SelectableText(record.key),
                    actions: [
                      TextButton(
                        onPressed: () async {
                          await Clipboard.setData(
                              ClipboardData(text: record.key));
                          if (ctx.mounted) {
                            _snack('API key copied');
                          }
                        },
                        child: const Text('Copy'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                );
              },
              child: const Text('Generate'),
            ),
          ],
        ),
        const Divider(height: 28),
        const Text('Webhook URL',
            style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextField(
          controller: _webhookCtrl,
          decoration: const InputDecoration(
            labelText: 'https://your-erp.example/webhooks/qrpress',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            OutlinedButton(
              onPressed: () {
                _store.saveWebhook(ws.id, _webhookCtrl.text);
                _snack('Webhook saved');
              },
              child: const Text('Save webhook'),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: () {
                _store.recordEvent(
                  AnalyticsEventType.testPrint,
                  workspaceId: ws.id,
                  metadata: {'webhook': 'test-event'},
                );
                _snack('Test event queued — production dispatches it '
                    'server-side to your endpoint');
              },
              icon: const Icon(Icons.send_outlined),
              label: const Text('Send test event'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _planCard(BuildContext context, Workspace ws, PlanTier tier) {
    final limits = PlanLimits.of(tier);
    final isCurrent = ws.plan == tier;
    final features = <String>[
      '${limits.seats} seat(s) · ${limits.maxWorkspaces} workspaces',
      limits.monthlyCreations < 0
          ? 'Unlimited QR creations'
          : '${limits.monthlyCreations} QR creations / month',
      'Batch up to ${limits.batchRowsPerJob} labels per job',
      if (limits.logoEmbedding) 'Logo embedding',
      if (limits.premiumTemplates) 'All templates',
      if (limits.brandProfile) 'Brand profiles',
      if (limits.apiAccess) 'API access + webhooks',
      if (limits.analyticsExport) 'Analytics CSV export',
    ];
    return Card(
      color: isCurrent
          ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.55)
          : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(tier.label,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Text('\$${tier.priceMonthlyUsd}/workspace/mo',
                    style: const TextStyle(color: Colors.grey)),
                const Spacer(),
                if (isCurrent)
                  const Chip(label: Text('Current plan'))
                else if (tier.index > ws.plan.index)
                  FilledButton(
                    onPressed: () => showCheckoutDialog(context, tier),
                    child: Text('Upgrade to ${tier.label}'),
                  )
                else
                  OutlinedButton(
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text('Downgrade to ${tier.label}?'),
                          content: const Text(
                              'Paid features (logo, API, larger batches) '
                              'switch off immediately.'),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: const Text('Cancel')),
                            FilledButton(
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text('Downgrade')),
                          ],
                        ),
                      );
                      if (ok == true) _store.setPlan(ws.id, tier);
                    },
                    child: Text('Switch to ${tier.label}'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final f in features)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(f, style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _swatches(int selected, ValueChanged<int> onPick) {
    return Wrap(
      spacing: 10,
      children: [
        for (final (_, value) in _brandSwatches)
          GestureDetector(
            onTap: () => onPick(value),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Color(value),
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected == value
                      ? Theme.of(context).colorScheme.primary
                      : Colors.black26,
                  width: selected == value ? 3 : 1,
                ),
              ),
              child: selected == value
                  ? Icon(Icons.check,
                      size: 16,
                      color: Color(value).computeLuminance() > 0.5
                          ? Colors.black
                          : Colors.white)
                  : null,
            ),
            // tooltip via semantics label hack kept simple: name shown in snackbar-free UI
          ),
      ],
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Text(text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
