import 'package:flutter/material.dart';

import 'qr_models.dart';

/// SaaS data models for QRPress (local-first edition).
///
/// The same shapes map 1:1 onto the Supabase schema in
/// `backend/supabase/schema.sql` — organisations, memberships, plans,
/// QR assets, print jobs, API keys and usage events.

// --------------------------------------------------------------------- plans

/// Subscription tiers, priced **per workspace**.
enum PlanTier {
  free('Free', 0),
  pro('Pro', 12),
  team('Team', 29);

  const PlanTier(this.label, this.priceMonthlyUsd);

  final String label;
  final int priceMonthlyUsd;

  static PlanTier fromName(String? name) => PlanTier.values.firstWhere(
        (p) => p.name == name,
        orElse: () => PlanTier.free,
      );
}

/// Hard limits for a plan. `-1` means unlimited.
class PlanLimits {
  const PlanLimits({
    required this.seats,
    required this.monthlyCreations,
    required this.batchRowsPerJob,
    required this.maxWorkspaces,
    required this.logoEmbedding,
    required this.premiumTemplates,
    required this.brandProfile,
    required this.apiAccess,
    required this.webhooks,
    required this.analyticsExport,
  });

  final int seats;
  final int monthlyCreations;
  final int batchRowsPerJob;
  final int maxWorkspaces;
  final bool logoEmbedding;
  final bool premiumTemplates;
  final bool brandProfile;
  final bool apiAccess;
  final bool webhooks;
  final bool analyticsExport;

  static const Map<PlanTier, PlanLimits> byTier = {
    PlanTier.free: PlanLimits(
      seats: 1,
      monthlyCreations: 50,
      batchRowsPerJob: 25,
      maxWorkspaces: 2,
      logoEmbedding: false,
      premiumTemplates: false,
      brandProfile: false,
      apiAccess: false,
      webhooks: false,
      analyticsExport: false,
    ),
    PlanTier.pro: PlanLimits(
      seats: 3,
      monthlyCreations: 1000,
      batchRowsPerJob: 500,
      maxWorkspaces: 5,
      logoEmbedding: true,
      premiumTemplates: true,
      brandProfile: true,
      apiAccess: false,
      webhooks: false,
      analyticsExport: true,
    ),
    PlanTier.team: PlanLimits(
      seats: 15,
      monthlyCreations: -1,
      batchRowsPerJob: 5000,
      maxWorkspaces: 20,
      logoEmbedding: true,
      premiumTemplates: true,
      brandProfile: true,
      apiAccess: true,
      webhooks: true,
      analyticsExport: true,
    ),
  };

  static PlanLimits of(PlanTier tier) => byTier[tier]!;
}

// ----------------------------------------------------------------- workspace

/// A tenant: one shop/branch/business. All QR assets, prints, team members
/// and usage are scoped to a workspace.
class Workspace {
  Workspace({
    required this.id,
    required this.name,
    this.industry = 'Retail',
    this.plan = PlanTier.free,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  String name;
  String industry;
  PlanTier plan;
  final DateTime createdAt;

  PlanLimits get limits => PlanLimits.of(plan);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'industry': industry,
        'plan': plan.name,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Workspace.fromJson(Map<String, dynamic> json) => Workspace(
        id: json['id'] as String? ?? 'personal',
        name: json['name'] as String? ?? 'My workspace',
        industry: json['industry'] as String? ?? 'Retail',
        plan: PlanTier.fromName(json['plan'] as String?),
        createdAt:
            DateTime.tryParse(json['createdAt'] as String? ?? ''),
      );
}

/// Roles a team member can hold inside a workspace.
enum WorkspaceRole {
  owner('Owner', true, true, true, true),
  admin('Admin', true, true, true, false),
  designer('Designer', true, false, false, false),
  printer('Printer', false, true, false, false),
  viewer('Viewer', false, false, false, false);

  const WorkspaceRole(
    this.label,
    this.canCreate,
    this.canPrint,
    this.canManageTeam,
    this.canManageBilling,
  );

  final String label;
  final bool canCreate;
  final bool canPrint;
  final bool canManageTeam;
  final bool canManageBilling;

  static WorkspaceRole fromName(String? name) =>
      WorkspaceRole.values.firstWhere(
        (r) => r.name == name,
        orElse: () => WorkspaceRole.viewer,
      );
}

class TeamMember {
  TeamMember({
    required this.id,
    required this.name,
    required this.email,
    this.role = WorkspaceRole.viewer,
    this.status = 'active', // active | invited
  });

  final String id;
  String name;
  String email;
  WorkspaceRole role;
  String status;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role.name,
        'status': status,
      };

  factory TeamMember.fromJson(Map<String, dynamic> json) => TeamMember(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        email: json['email'] as String? ?? '',
        role: WorkspaceRole.fromName(json['role'] as String?),
        status: json['status'] as String? ?? 'active',
      );
}

/// A company's brand colours, applied to every QR code in the workspace.
class BrandProfile {
  const BrandProfile({
    this.name = '',
    this.website = '',
    this.foregroundColor = 0xFF000000,
    this.backgroundColor = 0xFFFFFFFF,
    this.primaryColor = 0xFF0F766E,
  });

  final String name;
  final String website;
  final int foregroundColor;
  final int backgroundColor;
  final int primaryColor;

  BrandProfile copyWith({
    String? name,
    String? website,
    int? foregroundColor,
    int? backgroundColor,
    int? primaryColor,
  }) =>
      BrandProfile(
        name: name ?? this.name,
        website: website ?? this.website,
        foregroundColor: foregroundColor ?? this.foregroundColor,
        backgroundColor: backgroundColor ?? this.backgroundColor,
        primaryColor: primaryColor ?? this.primaryColor,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'website': website,
        'foregroundColor': foregroundColor,
        'backgroundColor': backgroundColor,
        'primaryColor': primaryColor,
      };

  factory BrandProfile.fromJson(Map<String, dynamic> json) => BrandProfile(
        name: json['name'] as String? ?? '',
        website: json['website'] as String? ?? '',
        foregroundColor: json['foregroundColor'] as int? ?? 0xFF000000,
        backgroundColor: json['backgroundColor'] as int? ?? 0xFFFFFFFF,
        primaryColor: json['primaryColor'] as int? ?? 0xFF0F766E,
      );
}

// ------------------------------------------------------------------ analytics

enum AnalyticsEventType {
  qrCreated('QR created', Icons.qr_code_2),
  qrPrinted('QR printed', Icons.print),
  pngSaved('PNG saved', Icons.save_alt),
  qrShared('QR shared', Icons.share),
  batchCreated('Batch generated', Icons.layers),
  templateApplied('Template applied', Icons.dashboard_customize),
  testPrint('Test print', Icons.receipt_long);

  const AnalyticsEventType(this.label, this.icon);

  final String label;
  final IconData icon;

  static AnalyticsEventType fromName(String? name) =>
      AnalyticsEventType.values.firstWhere(
        (e) => e.name == name,
        orElse: () => AnalyticsEventType.qrCreated,
      );
}

class AnalyticsEvent {
  const AnalyticsEvent({
    required this.id,
    required this.workspaceId,
    required this.type,
    required this.createdAt,
    this.metadata = const {},
  });

  final String id;
  final String workspaceId;
  final AnalyticsEventType type;
  final DateTime createdAt;
  final Map<String, String> metadata;

  Map<String, dynamic> toJson() => {
        'id': id,
        'workspaceId': workspaceId,
        'type': type.name,
        'createdAt': createdAt.toIso8601String(),
        'metadata': metadata,
      };

  factory AnalyticsEvent.fromJson(Map<String, dynamic> json) {
    final meta = <String, String>{};
    (json['metadata'] as Map?)?.forEach((k, v) => meta['$k'] = '$v');
    return AnalyticsEvent(
      id: json['id'] as String? ?? '',
      workspaceId: json['workspaceId'] as String? ?? 'personal',
      type: AnalyticsEventType.fromName(json['type'] as String?),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
              DateTime.now(),
      metadata: meta,
    );
  }
}

// ----------------------------------------------------------------- templates

/// A ready-made QR design for a retail use-case (label, shelf tag, …).
class QrTemplate {
  const QrTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.category,
    required this.contentType,
    required this.fields,
    required this.caption,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.errorLevel,
    this.requiredTier = PlanTier.free,
  });

  final String id;
  final String name;
  final String description;
  final IconData icon;
  final String category;
  final QrContentType contentType;
  final Map<String, String> fields;
  final String caption;
  final Color foregroundColor;
  final Color backgroundColor;
  final QrErrorLevel errorLevel;
  final PlanTier requiredTier;

  bool get isPremium => requiredTier != PlanTier.free;
}

// -------------------------------------------------------------------- api keys

class ApiKeyRecord {
  const ApiKeyRecord({
    required this.id,
    required this.label,
    required this.key,
    required this.keyPrefix,
    required this.createdAt,
  });

  final String id;
  final String label;
  final String key;
  final String keyPrefix;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'key': key,
        'keyPrefix': keyPrefix,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ApiKeyRecord.fromJson(Map<String, dynamic> json) => ApiKeyRecord(
        id: json['id'] as String? ?? '',
        label: json['label'] as String? ?? '',
        key: json['key'] as String? ?? '',
        keyPrefix: json['keyPrefix'] as String? ?? '',
        createdAt:
            DateTime.tryParse(json['createdAt'] as String? ?? '') ??
                DateTime.now(),
      );
}
