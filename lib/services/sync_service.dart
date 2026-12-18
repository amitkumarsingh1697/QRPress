import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../models/qr_models.dart';
import '../models/saas_models.dart';
import 'auth_service.dart';
import 'saas_store.dart';
import 'storage_service.dart';

/// Cloud sync (Supabase mode only; a no-op in local mode).
///
/// Pushes QR assets and usage events with deterministic UUIDs derived
/// from local ids, so re-syncs are idempotent upserts. Workspaces are
/// created server-side by the `handle_new_user` trigger (see
/// `backend/supabase/schema.sql`) and adopted into the local store by
/// [fetchOrganizations].
abstract final class SyncService {
  static final _uuidRe = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

  static bool _isUuid(String s) => _uuidRe.hasMatch(s);

  /// Deterministic UUIDv4-shaped id from any string key.
  static String uuidFromKey(String key) {
    final hex =
        sha256.convert(utf8.encode(key)).toString().replaceAll('-', '');
    final part1 = hex.substring(0, 8);
    final part2 = hex.substring(8, 12);
    final part3 = '4${hex.substring(13, 16)}';
    final part4 = '8${hex.substring(17, 20)}';
    final part5 = hex.substring(20, 32);
    return '$part1-$part2-$part3-$part4-$part5';
  }

  static supabase.SupabaseClient? get _client =>
      AuthService.instance.isSupabaseMode
          ? supabase.Supabase.instance.client
          : null;

  /// Adopt cloud organisations into the local store, then push locally
  /// created assets/events that belong to cloud workspaces.
  static Future<void> syncAll() async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return;
    try {
      final store = SaaSStore.instance;
      await store.init();
      final orgs = await fetchOrganizations(user.id);
      if (orgs.isNotEmpty) store.adoptCloudWorkspaces(orgs);

      final history = await StorageService.loadHistory();
      await _pushAssets(client, history, user.id);
      await _pushEvents(client, store.allEvents, user.id);
    } catch (e) {
      debugPrint('QRPress sync failed (will retry next launch): $e');
    }
  }

  static Future<List<Workspace>> fetchOrganizations(String userId) async {
    final client = _client;
    if (client == null) return const [];
    final rows = await client
        .from('memberships')
        .select('organizations(id, name, industry, plan, created_at)')
        .eq('user_id', userId);
    final orgs = <Workspace>[];
    for (final row in rows) {
      final org = row['organizations'] as Map<String, dynamic>?;
      if (org == null) continue;
      orgs.add(Workspace(
        id: org['id'] as String? ?? '',
        name: org['name'] as String? ?? 'Workspace',
        industry: org['industry'] as String? ?? 'Retail',
        plan: PlanTier.fromName(org['plan'] as String?),
        createdAt: DateTime.tryParse(org['created_at'] as String? ?? ''),
      ));
    }
    return orgs;
  }

  static Future<void> _pushAssets(
    supabase.SupabaseClient client,
    List<QrEntry> entries,
    String userId,
  ) async {
    final rows = <Map<String, dynamic>>[];
    for (final e in entries) {
      if (!_isUuid(e.workspaceId)) continue;
      rows.add({
        'id': uuidFromKey('asset:${e.id}'),
        'org_id': e.workspaceId,
        'created_by': userId,
        'type': e.type.name,
        'payload': e.payload,
        'caption': e.caption,
        'fields': e.fields,
        'foreground_color': e.foregroundColor,
        'background_color': e.backgroundColor,
        'error_level': e.errorLevel.name,
        'created_at': e.createdAt.toIso8601String(),
      });
    }
    await _upsertInChunks(client, 'qr_assets', rows);
  }

  static Future<void> _pushEvents(
    supabase.SupabaseClient client,
    List<AnalyticsEvent> events,
    String userId,
  ) async {
    final rows = <Map<String, dynamic>>[];
    for (final e in events) {
      if (!_isUuid(e.workspaceId)) continue;
      rows.add({
        'id': uuidFromKey('event:${e.id}'),
        'org_id': e.workspaceId,
        'event_type': e.type.name,
        'metadata': e.metadata,
        'created_at': e.createdAt.toIso8601String(),
      });
    }
    await _upsertInChunks(client, 'usage_events', rows);
  }

  /// Push a single newly-saved entry (best-effort, fire-and-forget).
  static Future<void> pushEntry(QrEntry entry) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null || !_isUuid(entry.workspaceId)) {
      return;
    }
    await _pushAssets(client, [entry], user.id);
  }

  static Future<void> _upsertInChunks(
    supabase.SupabaseClient client,
    String table,
    List<Map<String, dynamic>> rows,
  ) async {
    const chunk = 100;
    for (var i = 0; i < rows.length; i += chunk) {
      final end = i + chunk > rows.length ? rows.length : i + chunk;
      await client.from(table).upsert(rows.sublist(i, end), onConflict: 'id');
    }
  }

  // --------------------------------------------------------- admin (Supabase)

  /// All profiles (admin only — RLS `is_admin()` policies enforce server-side).
  static Future<List<Map<String, dynamic>>> fetchAllProfiles() async {
    final client = _client;
    if (client == null) return const [];
    return await client
        .from('profiles')
        .select('id, display_name, is_admin, last_seen_at, created_at')
        .order('created_at', ascending: false)
        .limit(200);
  }

  static Future<List<Map<String, dynamic>>> fetchAllOrganizations() async {
    final client = _client;
    if (client == null) return const [];
    return await client
        .from('organizations')
        .select('id, name, industry, plan, created_at')
        .order('created_at', ascending: false)
        .limit(200);
  }

  static Future<List<Map<String, dynamic>>> fetchRecentUsage(
      {int limit = 100}) async {
    final client = _client;
    if (client == null) return const [];
    return await client
        .from('usage_events')
        .select('id, org_id, event_type, metadata, created_at')
        .order('created_at', ascending: false)
        .limit(limit);
  }

  static Future<List<Map<String, dynamic>>> fetchAllMemberships() async {
    final client = _client;
    if (client == null) return const [];
    return await client
        .from('memberships')
        .select('org_id, user_id, role')
        .limit(500);
  }

  static Future<List<Map<String, dynamic>>> fetchAllAssets() async {
    final client = _client;
    if (client == null) return const [];
    return await client
        .from('qr_assets')
        .select('id, org_id, type, created_at')
        .order('created_at', ascending: false)
        .limit(500);
  }

  static Future<List<String>> fetchOrgIdsForUser(String userId) async {
    final client = _client;
    if (client == null) return const [];
    final rows =
        await client.from('memberships').select('org_id').eq('user_id', userId);
    return rows.map((r) => r['org_id'] as String? ?? '').where((id) => id.isNotEmpty).toList();
  }

  static Future<void> adminSetOrgPlan(String orgId, PlanTier tier) async {
    final client = _client;
    if (client == null) return;
    await client
        .from('organizations')
        .update({'plan': tier.name}).eq('id', orgId);
  }
}
