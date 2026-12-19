import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../models/qr_models.dart';
import '../models/saas_models.dart';
import '../services/auth_service.dart';
import '../services/saas_store.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/design_widgets.dart';

/// Admin console (admins only): every user, Free vs Paid, workspaces,
/// assets, prints and recent activity.
///
/// * Local mode: data comes from on-device accounts + the local store.
/// * Supabase mode: live tables via the `is_admin()` RLS policies —
///   the admin can read/update across all tenants; regular users cannot.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.allEntries, this.onBack});

  final List<QrEntry> allEntries;

  /// When embedded inline (Workspace → Admin console) instead of pushed
  /// as a route, shows a back button that returns to the workspace.
  final VoidCallback? onBack;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _auth = AuthService.instance;
  final _store = SaaSStore.instance;

  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _profiles = const [];
  List<Map<String, dynamic>> _orgs = const [];
  List<Map<String, dynamic>> _usage = const [];
  List<Map<String, dynamic>> _assets = const [];
  List<Map<String, dynamic>> _memberships = const [];

  bool get _supabase => _auth.isSupabaseMode;

  @override
  void initState() {
    super.initState();
    if (_supabase) _loadSupabase();
  }

  Future<void> _loadSupabase() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _profiles = await SyncService.fetchAllProfiles();
      _orgs = await SyncService.fetchAllOrganizations();
      _usage = await SyncService.fetchRecentUsage(limit: 200);
      _assets = await SyncService.fetchAllAssets();
      _memberships = await SyncService.fetchAllMemberships();
    } catch (e) {
      _error = '$e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ------------------------------------------------------------ data mapping

  List<AuthUser> get _users {
    if (!_supabase) return _auth.localUsers;
    final orgPlan = <String, PlanTier>{};
    for (final o in _orgs) {
      orgPlan[o['id'] as String? ?? ''] =
          PlanTier.fromName(o['plan'] as String?);
    }
    final userOrg = <String, String>{};
    for (final m in _memberships) {
      userOrg.putIfAbsent(
          m['user_id'] as String? ?? '', () => m['org_id'] as String? ?? '');
    }
    return _profiles.map((p) {
      final uid = p['id'] as String? ?? '';
      return AuthUser(
        id: uid,
        displayName: p['display_name'] as String? ?? 'User',
        email: p['email'] as String? ?? '',
        isAdmin: p['is_admin'] as bool? ?? false,
        planTier: orgPlan[userOrg[uid]] ?? PlanTier.free,
        createdAt: DateTime.tryParse(p['created_at'] as String? ?? ''),
        lastLoginAt: DateTime.tryParse(p['last_seen_at'] as String? ?? ''),
      );
    }).toList();
  }

  List<Workspace> get _workspaces {
    if (!_supabase) return _store.workspaces;
    return _orgs
        .map((o) => Workspace(
              id: o['id'] as String? ?? '',
              name: o['name'] as String? ?? 'Workspace',
              industry: o['industry'] as String? ?? 'Retail',
              plan: PlanTier.fromName(o['plan'] as String?),
              createdAt: DateTime.tryParse(o['created_at'] as String? ?? ''),
            ))
        .toList();
  }

  int get _assetCount => _supabase ? _assets.length : widget.allEntries.length;

  int get _printCount {
    if (_supabase) {
      return _usage.where((u) => u['event_type'] == 'qrPrinted').length;
    }
    return _store.allEvents
        .where((e) => e.type == AnalyticsEventType.qrPrinted)
        .length;
  }

  // ------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    if (!_auth.isAdmin) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          PremiumCard(
            child: Column(
              children: [
                Icon(Icons.lock_outline, size: 40),
                SizedBox(height: 12),
                Text('Authorization required',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                SizedBox(height: 6),
                Text(
                    'This area requires the admin role. Sign in with an '
                    'administrator credential — the role is checked on '
                    'every visit, not just at login.',
                    textAlign: TextAlign.center),
              ],
            ),
          ),
        ],
      );
    }

    return ListenableBuilder(
      listenable: Listenable.merge([_store, _auth]),
      builder: (context, _) {
        final users = _users;
        final workspaces = _workspaces;
        final paid = users
            .where((u) => (u.planTier ?? PlanTier.free) != PlanTier.free)
            .length;
        final free = users.length - paid;
        final weekAgo = DateTime.now().subtract(const Duration(days: 7));
        final newThisWeek = users
            .where((u) => (u.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                .isAfter(weekAgo))
            .length;

        final planCounts = <PlanTier, int>{};
        for (final w in workspaces) {
          planCounts[w.plan] = (planCounts[w.plan] ?? 0) + 1;
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            PremiumCard(
              gradientBorder: true,
              child: Row(
                children: [
                  if (widget.onBack != null)
                    IconButton(
                      tooltip: 'Back to workspace',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: widget.onBack,
                    ),
                  const GradientIconTile(
                    icon: Icons.admin_panel_settings_outlined,
                    gradient: AppColors.accentGradient,
                    size: 52,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Admin console',
                            style: TextStyle(
                                fontFamily: 'Sora',
                                fontSize: 19,
                                fontWeight: FontWeight.w700)),
                        Text(
                          '${_auth.currentUser?.displayName ?? ''} · ${_auth.currentUser?.email ?? _auth.currentUser?.username ?? ''}',
                          style: const TextStyle(
                              color: Colors.grey, fontSize: 13.5),
                        ),
                        Text(
                          _supabase
                              ? 'Live Supabase data · all tenants'
                              : 'Local demo data · connect Supabase for real multi-user data',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh',
                    icon: const Icon(Icons.refresh),
                    onPressed: _loading
                        ? null
                        : () async {
                            if (_supabase) await _loadSupabase();
                            setState(() {});
                          },
                  ),
                ],
              ),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('Load error: $_error',
                    style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 16),
            _stats(users.length, paid, free, _assetCount, _printCount,
                newThisWeek),
            const SizedBox(height: 16),
            _planBars(context, planCounts, workspaces.length),
            _section('Users (${users.length})'),
            if (users.isEmpty)
              const Text('No users yet — register an account to see it here.')
            else
              ...users.map((u) => _userTile(context, u)),
            _section('Workspaces (${workspaces.length})'),
            if (workspaces.isEmpty)
              const Text('No workspaces found.')
            else
              ...workspaces.map((w) => _workspaceTile(context, w)),
            _section('Recent activity'),
            _activityCard(context),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Text(title,
            style: const TextStyle(
                fontFamily: 'Sora', fontSize: 17, fontWeight: FontWeight.w700)),
      );

  Widget _stats(int total, int paid, int free, int assets, int prints,
      int newWeek) {
    final stats = <(IconData, String, int, Gradient)>[
      (Icons.people_outline, 'Users', total, AppColors.primaryGradient),
      (Icons.workspace_premium_outlined, 'Paid', paid, AppColors.accentGradient),
      (Icons.person_outline, 'Free', free, AppColors.primaryGradient),
      (Icons.qr_code_2, 'QR assets', assets, AppColors.primaryGradient),
      (Icons.print, 'Prints', prints, AppColors.accentGradient),
      (Icons.person_add_outlined, 'New (7d)', newWeek, AppColors.primaryGradient),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final cellWidth = (constraints.maxWidth - 20) / 3;
        final aspect = (cellWidth / 118).clamp(0.85, 2.4).toDouble();
        return GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: aspect,
          children: [
            for (var i = 0; i < stats.length; i++)
              AnimatedEntrance(
                index: i,
                child: PremiumCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GradientIconTile(
                          icon: stats[i].$1, gradient: stats[i].$4, size: 38),
                      const SizedBox(height: 8),
                      Text('${stats[i].$3}',
                          style: const TextStyle(
                              fontFamily: 'Sora',
                              fontSize: 20,
                              fontWeight: FontWeight.w700)),
                      Text(stats[i].$2,
                          style: const TextStyle(
                              fontSize: 11, color: Colors.grey),
                          textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _planBars(BuildContext context, Map<PlanTier, int> counts, int total) {
    return PremiumCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Workspaces by plan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          for (final tier in PlanTier.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  SizedBox(
                      width: 64,
                      child: Text(tier.label,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600))),
                  Expanded(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: 0,
                        end: total == 0
                            ? 0
                            : (counts[tier] ?? 0) / total,
                      ),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      builder: (context, t, _) => ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                            value: t, minHeight: 9),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('${counts[tier] ?? 0}'),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _userTile(BuildContext context, AuthUser user) {
    final plan = user.planTier ?? PlanTier.free;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: GradientIconTile(
          icon: user.isAdmin
              ? Icons.admin_panel_settings_outlined
              : Icons.person_outline,
          gradient: user.isAdmin
              ? AppColors.accentGradient
              : AppColors.primaryGradient,
          size: 42,
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(user.displayName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 8),
            if (user.isAdmin)
              const Chip(
                visualDensity: VisualDensity.compact,
                label: Text('ADMIN', style: TextStyle(fontSize: 10)),
              ),
            const SizedBox(width: 6),
            Chip(
              visualDensity: VisualDensity.compact,
              label: Text(plan.label, style: const TextStyle(fontSize: 10)),
            ),
          ],
        ),
        subtitle: Text(
          [
            if (user.email.isNotEmpty) user.email,
            if (user.username != null) '@${user.username}',
            if (user.createdAt != null) 'joined ${_fmtDate(user.createdAt!)}',
            'last login ${user.lastLoginAt == null ? '—' : _fmtDate(user.lastLoginAt!)}',
          ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert),
          onSelected: (value) => _userAction(user, value),
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'plan_free', child: Text('Set plan: Free')),
            const PopupMenuItem(value: 'plan_pro', child: Text('Set plan: Pro')),
            const PopupMenuItem(value: 'plan_team', child: Text('Set plan: Team')),
            if (!_supabase)
              PopupMenuItem(
                value: 'toggle_admin',
                child: Text(user.isAdmin ? 'Remove admin' : 'Make admin'),
              ),
            if (!_supabase && user.username != 'admin')
              const PopupMenuItem(
                  value: 'delete', child: Text('Delete account')),
          ],
        ),
      ),
    );
  }

  Widget _workspaceTile(BuildContext context, Workspace ws) {
    final members = _supabase
        ? _memberships.where((m) => m['org_id'] == ws.id).length
        : (_store.membersOf(ws.id).length);
    final assets = _supabase
        ? _assets.where((a) => a['org_id'] == ws.id).length
        : widget.allEntries.where((e) => e.workspaceId == ws.id).length;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: const GradientIconTile(
            icon: Icons.business_outlined, size: 42),
        title: Text(ws.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
            '${ws.industry} · $members member(s) · $assets QR asset(s) · created ${_fmtDate(ws.createdAt)}'),
        trailing: Chip(label: Text(ws.plan.label)),
        onTap: () => _workspacePlanMenu(context, ws),
      ),
    );
  }

  Widget _activityCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_supabase) {
      if (_usage.isEmpty) {
        return const PremiumCard(
            child: Text('No cloud activity yet — events sync after logins.'));
      }
      final orgName = <String, String>{
        for (final o in _orgs) (o['id'] as String? ?? ''): o['name'] as String? ?? '',
      };
      return PremiumCard(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            for (final u in _usage.take(12))
              ListTile(
                dense: true,
                leading: const Icon(Icons.bolt_outlined),
                title: Text('${u['event_type'] ?? ''}'),
                subtitle: Text(orgName[u['org_id']] ?? ''),
                trailing: Text(_fmtDate(
                    DateTime.tryParse(u['created_at'] as String? ?? '') ??
                        DateTime.now())),
              ),
          ],
        ),
      );
    }

    final events = _store.allEvents.take(12).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (events.isEmpty) {
      return const PremiumCard(
          child: Text('No activity yet — create or print a QR code.'));
    }
    final wsName = <String, String>{
      for (final w in _store.workspaces) w.id: w.name,
    };
    return PremiumCard(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          for (final e in events)
            ListTile(
              dense: true,
              leading: Icon(e.type.icon,
                  color: scheme.primary),
              title: Text(e.type.label),
              subtitle: Text(
                [wsName[e.workspaceId] ?? '', ...e.metadata.values]
                    .where((s) => s.isNotEmpty)
                    .join(' · '),
              ),
              trailing: Text(_fmtDate(e.createdAt)),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ actions

  Future<void> _userAction(AuthUser user, String action) async {
    try {
      if (action.startsWith('plan_')) {
        final tier = PlanTier.fromName(action.substring(5));
        if (_supabase) {
          final orgIds = await SyncService.fetchOrgIdsForUser(user.id);
          for (final orgId in orgIds) {
            await SyncService.adminSetOrgPlan(orgId, tier);
          }
          await _loadSupabase();
        } else if (user.username != null) {
          await _auth.setLocalAccountPlan(user.username!, tier);
        }
        _snack('${user.displayName} → ${tier.label} plan');
        return;
      }
      if (action == 'toggle_admin') {
        if (user.username != null) {
          await _auth.setLocalAccountAdmin(user.username!, !user.isAdmin);
        }
        _snack('Admin rights updated');
        return;
      }
      if (action == 'delete' && user.username != null) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Delete ${user.displayName}?'),
            content: const Text('This removes the local account.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Delete')),
            ],
          ),
        );
        if (ok == true) {
          await _auth.deleteLocalAccount(user.username!);
          _snack('Account deleted');
        }
      }
    } catch (e) {
      _snack('Failed: $e');
    }
  }

  Future<void> _workspacePlanMenu(BuildContext context, Workspace ws) async {
    final supabaseClient =
        _auth.isSupabaseMode ? supabase.Supabase.instance.client : null;
    final picked = await showDialog<PlanTier>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('${ws.name} — set plan'),
        children: [
          for (final tier in PlanTier.values)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(tier),
              child: Text(
                  '${tier.label} · \$${tier.priceMonthlyUsd}/mo${ws.plan == tier ? '  (current)' : ''}'),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    try {
      if (_supabase && supabaseClient != null) {
        await SyncService.adminSetOrgPlan(ws.id, picked);
        await _loadSupabase();
      } else {
        _store.setPlan(ws.id, picked);
      }
      _snack('${ws.name} → ${picked.label}');
    } catch (e) {
      _snack('Failed: $e');
    }
  }

  String _fmtDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
