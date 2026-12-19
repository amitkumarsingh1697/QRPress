import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/qr_models.dart';
import '../models/saas_models.dart';

/// Local-first SaaS store: workspaces, team, plans, branding, API keys and
/// usage analytics, persisted in SharedPreferences.
///
/// This is the on-device counterpart of the Supabase schema in
/// `backend/supabase/schema.sql`. The public API intentionally mirrors the
/// future cloud repositories (workspace-scoped, plan-aware), so wiring the
/// backend later means swapping this implementation, not the UI.
class SaaSStore extends ChangeNotifier {
  SaaSStore._();

  static final SaaSStore instance = SaaSStore._();

  static const _key = 'saas_store_v2';
  static const personalWorkspaceId = 'personal';

  bool _loaded = false;
  bool get isLoaded => _loaded;

  List<Workspace> _workspaces = [];
  String _activeId = personalWorkspaceId;
  final Map<String, List<TeamMember>> _members = {};
  final Map<String, BrandProfile> _brands = {};
  final Map<String, List<ApiKeyRecord>> _apiKeys = {};
  final Map<String, String> _webhooks = {};
  List<AnalyticsEvent> _events = [];

  List<Workspace> get workspaces => List.unmodifiable(_workspaces);

  Workspace get activeWorkspace => _workspaces.firstWhere(
        (w) => w.id == _activeId,
        orElse: () => _workspaces.first,
      );

  PlanTier get activePlan => activeWorkspace.plan;
  PlanLimits get activeLimits => activeWorkspace.limits;

  List<TeamMember> membersOf(String workspaceId) =>
      List.unmodifiable(_members[workspaceId] ?? const []);
  List<TeamMember> get activeMembers => membersOf(activeWorkspace.id);

  BrandProfile brandOf(String workspaceId) =>
      _brands[workspaceId] ?? const BrandProfile();
  BrandProfile get activeBrand => brandOf(activeWorkspace.id);

  List<ApiKeyRecord> apiKeysOf(String workspaceId) =>
      List.unmodifiable(_apiKeys[workspaceId] ?? const []);

  String webhookOf(String workspaceId) => _webhooks[workspaceId] ?? '';

  List<AnalyticsEvent> eventsOf(String workspaceId) => _events
      .where((e) => e.workspaceId == workspaceId)
      .toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  // -------------------------------------------------------------------- init

  Future<void> init() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      _seed();
    } else {
      try {
        _decode(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        _seed();
      }
    }
    _loaded = true;
    notifyListeners();
  }

  void _seed() {
    _workspaces = [
      Workspace(id: personalWorkspaceId, name: 'My Store', industry: 'Retail'),
    ];
    _activeId = personalWorkspaceId;
    _members[personalWorkspaceId] = [
      TeamMember(
        id: 'you',
        name: 'You',
        email: 'you@yourbusiness.com',
        role: WorkspaceRole.owner,
      ),
    ];
    _events = [];
  }

  void _decode(Map<String, dynamic> json) {
    _workspaces = ((json['workspaces'] as List?) ?? [])
        .map((e) => Workspace.fromJson(e as Map<String, dynamic>))
        .toList();
    if (_workspaces.isEmpty) _seed();
    _activeId = json['activeId'] as String? ?? personalWorkspaceId;
    if (!_workspaces.any((w) => w.id == _activeId)) {
      _activeId = _workspaces.first.id;
    }
    ((json['members'] as Map?) ?? {}).forEach((k, v) {
      _members['$k'] = ((v as List?) ?? [])
          .map((e) => TeamMember.fromJson(e as Map<String, dynamic>))
          .toList();
    });
    ((json['brands'] as Map?) ?? {}).forEach((k, v) {
      _brands['$k'] = BrandProfile.fromJson(v as Map<String, dynamic>);
    });
    ((json['apiKeys'] as Map?) ?? {}).forEach((k, v) {
      _apiKeys['$k'] = ((v as List?) ?? [])
          .map((e) => ApiKeyRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    });
    ((json['webhooks'] as Map?) ?? {}).forEach((k, v) {
      _webhooks['$k'] = '$v';
    });
    _events = ((json['events'] as List?) ?? [])
        .map((e) => AnalyticsEvent.fromJson(e as Map<String, dynamic>))
        .toList();
    for (final ws in _workspaces) {
      _members.putIfAbsent(ws.id, () => []);
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'workspaces': _workspaces.map((w) => w.toJson()).toList(),
        'activeId': _activeId,
        'members': _members.map(
            (k, v) => MapEntry(k, v.map((m) => m.toJson()).toList())),
        'brands': _brands.map((k, v) => MapEntry(k, v.toJson())),
        'apiKeys': _apiKeys.map(
            (k, v) => MapEntry(k, v.map((a) => a.toJson()).toList())),
        'webhooks': _webhooks,
        'events': _events.map((e) => e.toJson()).toList(),
      }),
    );
    notifyListeners();
  }

  /// Test helper: wipe in-memory + persisted state.
  @visibleForTesting
  Future<void> resetForTesting() async {
    _workspaces = [];
    _members.clear();
    _brands.clear();
    _apiKeys.clear();
    _webhooks.clear();
    _events = [];
    _loaded = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  // --------------------------------------------------------------- workspaces

  bool canCreateWorkspace() =>
      _workspaces.length < activeLimits.maxWorkspaces;

  Workspace createWorkspace(String name, String industry) {
    final ws = Workspace(
      id: QrEntry.newId(),
      name: name.trim().isEmpty ? 'New workspace' : name.trim(),
      industry: industry,
      // A new workspace inherits the plan of the one you created it from,
      // so upgrades carry over while you explore.
      plan: activePlan,
    );
    _workspaces.add(ws);
    _members[ws.id] = [
      TeamMember(
        id: 'you',
        name: 'You',
        email: 'you@yourbusiness.com',
        role: WorkspaceRole.owner,
      ),
    ];
    _activeId = ws.id;
    _save();
    return ws;
  }

  List<AnalyticsEvent> get allEvents => List.unmodifiable(_events);

  /// Merge cloud organisations (Supabase mode) into the local store.
  /// Cloud rows win on name/industry/plan; local-only workspaces are kept.
  void adoptCloudWorkspaces(List<Workspace> cloud) {
    if (cloud.isEmpty) return;
    for (final c in cloud) {
      final idx = _workspaces.indexWhere((w) => w.id == c.id);
      if (idx >= 0) {
        _workspaces[idx] = c;
      } else {
        _workspaces.add(c);
        _members.putIfAbsent(c.id, () => [
              TeamMember(
                id: 'you',
                name: 'You',
                email: 'you@yourbusiness.com',
                role: WorkspaceRole.owner,
              ),
            ]);
      }
    }
    if (!_workspaces.any((w) => w.id == _activeId)) {
      _activeId = _workspaces.first.id;
    } else if (_activeId == personalWorkspaceId &&
        cloud.any((c) => c.id != personalWorkspaceId)) {
      // Fresh device / first cloud login: land in the cloud workspace
      // (the seeded local "personal" workspace stays in the switcher).
      _activeId = cloud.firstWhere((c) => c.id != personalWorkspaceId).id;
    }
    _save();
  }

  void switchWorkspace(String id) {
    if (!_workspaces.any((w) => w.id == id)) return;
    _activeId = id;
    _save();
  }

  void renameWorkspace(String id, String name, String industry) {
    final ws = _workspaces.firstWhere((w) => w.id == id);
    ws.name = name.trim().isEmpty ? ws.name : name.trim();
    ws.industry = industry;
    _save();
  }

  bool deleteWorkspace(String id) {
    if (_workspaces.length <= 1) return false;
    _workspaces.removeWhere((w) => w.id == id);
    _members.remove(id);
    _brands.remove(id);
    _apiKeys.remove(id);
    _webhooks.remove(id);
    _events.removeWhere((e) => e.workspaceId == id);
    if (_activeId == id) _activeId = _workspaces.first.id;
    _save();
    return true;
  }

  // --------------------------------------------------------------------- team

  bool canAddMember(String workspaceId) {
    final ws = _workspaces.firstWhere((w) => w.id == workspaceId);
    return (_members[workspaceId]?.length ?? 0) < ws.limits.seats;
  }

  void inviteMember(String workspaceId, String email, WorkspaceRole role) {
    final trimmed = email.trim();
    if (trimmed.isEmpty) return;
    _members.putIfAbsent(workspaceId, () => []).add(
          TeamMember(
            id: QrEntry.newId(),
            name: trimmed.split('@').first,
            email: trimmed,
            role: role,
            status: 'invited',
          ),
        );
    _save();
  }

  void setMemberRole(String workspaceId, String memberId, WorkspaceRole role) {
    final list = _members[workspaceId] ?? [];
    for (final m in list) {
      if (m.id == memberId && m.role != WorkspaceRole.owner) m.role = role;
    }
    _save();
  }

  void removeMember(String workspaceId, String memberId) {
    final list = _members[workspaceId] ?? [];
    list.removeWhere((m) => m.id == memberId && m.role != WorkspaceRole.owner);
    _save();
  }

  // -------------------------------------------------------------------- brand

  void saveBrand(String workspaceId, BrandProfile brand) {
    _brands[workspaceId] = brand;
    _save();
  }

  // ---------------------------------------------------------------------- api

  /// Generate a new API key. The full key is returned once (callers should
  /// show it immediately); only prefix + full key are stored locally in
  /// this local-first build — the cloud schema stores a hash instead.
  ApiKeyRecord generateApiKey(String workspaceId, String label) {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final rnd = Random.secure();
    final secret = List.generate(
        32, (_) => chars[rnd.nextInt(chars.length)]).join();
    final key = 'qp_live_$secret';
    final record = ApiKeyRecord(
      id: QrEntry.newId(),
      label: label.trim().isEmpty ? 'Production key' : label.trim(),
      key: key,
      keyPrefix: key.substring(0, 16),
      createdAt: DateTime.now(),
    );
    _apiKeys.putIfAbsent(workspaceId, () => []).add(record);
    _save();
    return record;
  }

  void revokeApiKey(String workspaceId, String keyId) {
    _apiKeys[workspaceId]?.removeWhere((k) => k.id == keyId);
    _save();
  }

  void saveWebhook(String workspaceId, String url) {
    _webhooks[workspaceId] = url.trim();
    _save();
  }

  // -------------------------------------------------------------------- plans

  /// Activate a plan for a workspace. In production this is driven by the
  /// Stripe webhook (`subscription.created/updated`); locally it records
  /// the activation immediately.
  void setPlan(String workspaceId, PlanTier tier) {
    _workspaces.firstWhere((w) => w.id == workspaceId).plan = tier;
    _save();
  }

  // ------------------------------------------------------------------ events

  void recordEvent(
    AnalyticsEventType type, {
    String? workspaceId,
    Map<String, String> metadata = const {},
    DateTime? at,
  }) {
    _events.add(
      AnalyticsEvent(
        id: QrEntry.newId(),
        workspaceId: workspaceId ?? activeWorkspace.id,
        type: type,
        createdAt: at ?? DateTime.now(),
        metadata: metadata,
      ),
    );
    // Keep the log bounded (newest 2000 events) so storage stays small.
    if (_events.length > 2000) {
      _events = _events.sublist(_events.length - 2000);
    }
    _save();
  }

  /// One-time migration: turn pre-SaaS history into `qrCreated` events.
  void importHistoryEvents(List<QrEntry> entries) {
    if (_events.isNotEmpty || entries.isEmpty) return;
    for (final e in entries) {
      _events.add(
        AnalyticsEvent(
          id: QrEntry.newId(),
          workspaceId: e.workspaceId,
          type: AnalyticsEventType.qrCreated,
          createdAt: e.createdAt,
          metadata: {'type': e.type.name, 'caption': e.caption},
        ),
      );
    }
    _save();
  }

  int countEvents(
    String workspaceId,
    AnalyticsEventType type, {
    bool thisMonth = false,
  }) {
    final now = DateTime.now();
    return _events.where((e) {
      if (e.workspaceId != workspaceId || e.type != type) return false;
      return !thisMonth ||
          (e.createdAt.year == now.year && e.createdAt.month == now.month);
    }).length;
  }

  int creationsThisMonth(String workspaceId) =>
      countEvents(workspaceId, AnalyticsEventType.qrCreated, thisMonth: true);

  bool canCreateMore([String? workspaceId]) {
    final ws = workspaceId == null
        ? activeWorkspace
        : _workspaces.firstWhere((w) => w.id == workspaceId);
    final limit = ws.limits.monthlyCreations;
    if (limit < 0) return true;
    return creationsThisMonth(ws.id) < limit;
  }

  bool canBatch(String workspaceId, int rows) {
    final ws = _workspaces.firstWhere((w) => w.id == workspaceId);
    return rows <= ws.limits.batchRowsPerJob;
  }

  Map<AnalyticsEventType, int> eventCounts(String workspaceId) {
    final counts = <AnalyticsEventType, int>{};
    for (final e in _events.where((e) => e.workspaceId == workspaceId)) {
      counts[e.type] = (counts[e.type] ?? 0) + 1;
    }
    return counts;
  }

  String analyticsCsv(String workspaceId) {
    String cell(Object? v) {
      final s = '${v ?? ''}'.replaceAll('"', '""');
      return '"$s"';
    }

    final lines = <String>['timestamp,event,metadata'];
    for (final e in eventsOf(workspaceId)) {
      lines.add([
        e.createdAt.toIso8601String(),
        e.type.name,
        jsonEncode(e.metadata),
      ].map(cell).join(','));
    }
    return lines.join('\n');
  }

  /// Full workspace backup (metadata + events; QR entries are exported by
  /// the caller so history stays the source of truth for assets).
  String exportWorkspaceJson(String workspaceId, List<QrEntry> entries) {
    final ws = _workspaces.firstWhere((w) => w.id == workspaceId);
    return jsonEncode({
      'exportedAt': DateTime.now().toIso8601String(),
      'app': 'QRPress',
      'workspace': ws.toJson(),
      'brand': brandOf(workspaceId).toJson(),
      'members': membersOf(workspaceId).map((m) => m.toJson()).toList(),
      'webhook': webhookOf(workspaceId),
      'qrAssets': entries.map((e) => e.toJson()).toList(),
      'events': eventsOf(workspaceId).map((e) => e.toJson()).toList(),
    });
  }
}
