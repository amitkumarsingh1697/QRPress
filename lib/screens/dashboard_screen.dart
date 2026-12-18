import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/qr_models.dart';
import '../models/saas_models.dart';
import '../services/saas_store.dart';
import '../widgets/design_widgets.dart';
import '../widgets/upgrade_dialog.dart';

/// SaaS dashboard for the active workspace: plan usage, print/create
/// analytics from real in-app events, and recent activity.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.workspaceEntries,
    required this.onOpenWorkspace,
  });

  /// History entries already filtered to the active workspace.
  final List<QrEntry> workspaceEntries;
  final VoidCallback onOpenWorkspace;

  @override
  Widget build(BuildContext context) {
    final store = SaaSStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final ws = store.activeWorkspace;
        final limits = ws.limits;
        final counts = store.eventCounts(ws.id);
        final creations = store.creationsThisMonth(ws.id);
        final creationsUnlimited = limits.monthlyCreations < 0;
        final byType = <QrContentType, int>{};
        for (final e in workspaceEntries) {
          byType[e.type] = (byType[e.type] ?? 0) + 1;
        }
        final recent = store.eventsOf(ws.id).take(8).toList();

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
                      children: [
                        const GradientIconTile(
                          icon: Icons.storefront_outlined,
                          size: 50,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(ws.name,
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700)),
                              Text('${ws.industry} · ${store.activeMembers.length}/${limits.seats} seats'),
                            ],
                          ),
                        ),
                        Chip(
                          label: Text(ws.plan.label),
                          avatar: const Icon(Icons.workspace_premium_outlined,
                              size: 16),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('QR codes created this month'),
                        Text(creationsUnlimited
                            ? '$creations · unlimited'
                            : '$creations / ${limits.monthlyCreations}'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: 0,
                        end: creationsUnlimited
                            ? 0.0
                            : (creations / limits.monthlyCreations)
                                .clamp(0.0, 1.0)
                                .toDouble(),
                      ),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.easeOutCubic,
                      builder: (context, t, _) => ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: creationsUnlimited ? null : t,
                          minHeight: 8,
                        ),
                      ),
                    ),
                    if (!creationsUnlimited &&
                        creations >= limits.monthlyCreations) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () => showUpgradeDialog(context,
                            feature: 'Unlimited QR codes'),
                        icon: const Icon(Icons.arrow_upward),
                        label: const Text('Monthly limit reached — upgrade'),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onOpenWorkspace,
                            icon: const Icon(Icons.business_outlined),
                            label: const Text('Workspace & team'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: !limits.analyticsExport
                                ? () => showUpgradeDialog(context,
                                    feature: 'Analytics export')
                                : () async {
                                    final csv = store.analyticsCsv(ws.id);
                                    await Share.shareXFiles([
                                      XFile.fromData(
                                        utf8.encode(csv),
                                        name: 'qrpress-analytics.csv',
                                        mimeType: 'text/csv',
                                      ),
                                    ], subject: 'QRPress analytics');
                                  },
                            icon: Icon(limits.analyticsExport
                                ? Icons.download
                                : Icons.lock_outline),
                            label: const Text('Export CSV'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _statGrid(context, counts, workspaceEntries.length),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('QR codes by type',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    if (byType.isEmpty)
                      const Text('No QR codes yet — create your first one '
                          'from the Create tab.')
                    else
                      ...byType.entries.map((e) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              children: [
                                Icon(e.key.icon, size: 18),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 90,
                                  child: Text(e.key.label),
                                ),
                                Expanded(
                                  child: LinearProgressIndicator(
                                    value: e.value /
                                        workspaceEntries.length.clamp(1, 1 << 30),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text('${e.value}'),
                              ],
                            ),
                          )),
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
                    const Text('Recent activity',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    if (recent.isEmpty)
                      const Text('Activity will appear here as you create '
                          'and print QR codes.')
                    else
                      ...recent.map(
                        (e) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(e.type.icon),
                          title: Text(e.type.label),
                          subtitle: Text(e.metadata.values.join(' · ')),
                          trailing: Text(_fmt(e.createdAt)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _statGrid(BuildContext context, Map<AnalyticsEventType, int> counts,
      int assetCount) {
    int c(AnalyticsEventType t) => counts[t] ?? 0;
    final stats = <(IconData, String, int)>[
      (Icons.qr_code_2, 'QR assets', assetCount),
      (Icons.print, 'Prints', c(AnalyticsEventType.qrPrinted)),
      (Icons.layers, 'Batches', c(AnalyticsEventType.batchCreated)),
      (Icons.save_alt, 'PNG saves', c(AnalyticsEventType.pngSaved)),
      (Icons.share, 'Shares', c(AnalyticsEventType.qrShared)),
      (Icons.receipt_long, 'Test prints', c(AnalyticsEventType.testPrint)),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep cards ~110px tall on phones and wide screens alike.
        final cellWidth = (constraints.maxWidth - 20) / 3;
        final aspect = (cellWidth / 110).clamp(0.85, 2.6).toDouble();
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
                  GradientIconTile(icon: stats[i].$1, size: 38),
                  const SizedBox(height: 8),
                  Text('${stats[i].$3}',
                      style: const TextStyle(
                          fontFamily: 'Sora',
                          fontSize: 20,
                          fontWeight: FontWeight.w700)),
                  Text(stats[i].$2,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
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

  String _fmt(DateTime d) {
    final now = DateTime.now();
    final diff = now.difference(d);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 30) return '${diff.inDays}d ago';
    return '${d.day}/${d.month}/${d.year}';
  }
}
