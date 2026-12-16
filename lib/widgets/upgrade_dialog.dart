import 'package:flutter/material.dart';

import '../models/saas_models.dart';
import '../services/saas_store.dart';

/// Paywall dialog shown when a plan-gated feature is tapped.
///
/// In production this routes to Stripe Checkout; the local-first build
/// activates the tier immediately so the whole SaaS flow can be evaluated
/// (see `docs/SAAS_ARCHITECTURE.md` → Billing).
Future<void> showUpgradeDialog(
  BuildContext context, {
  required String feature,
  String? detail,
}) async {
  final store = SaaSStore.instance;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.workspace_premium_outlined),
      title: Text('$feature is a paid feature'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(detail ??
              'Upgrade your workspace to unlock $feature — and everything '
                  'else in Pro/Team.'),
          const SizedBox(height: 12),
          const _PlanLine(tier: PlanTier.pro),
          const _PlanLine(tier: PlanTier.team),
          const SizedBox(height: 8),
          Text(
            'Current plan: ${store.activeWorkspace.name} is on '
            '${store.activePlan.label}.',
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Not now'),
        ),
        FilledButton(
          onPressed: () async {
            Navigator.of(ctx).pop();
            await showCheckoutDialog(context, PlanTier.pro);
          },
          child: const Text('Upgrade to Pro'),
        ),
      ],
    ),
  );
}

class _PlanLine extends StatelessWidget {
  const _PlanLine({required this.tier});

  final PlanTier tier;

  @override
  Widget build(BuildContext context) {
    final limits = PlanLimits.of(tier);
    final bits = <String>[
      '${limits.seats} seats',
      limits.monthlyCreations < 0
          ? 'unlimited QR codes'
          : '${limits.monthlyCreations} QR codes/mo',
      '${limits.batchRowsPerJob}-row batches',
      if (limits.logoEmbedding) 'logo embedding',
      if (limits.apiAccess) 'API + webhooks',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle_outline,
              size: 16, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${tier.label} · \$${tier.priceMonthlyUsd}/workspace/mo — '
              '${bits.join(' · ')}',
            ),
          ),
        ],
      ),
    );
  }
}

/// Demo checkout sheet. Validates a card-shaped input and activates the
/// plan locally. Swap the body for Stripe Checkout in production.
Future<void> showCheckoutDialog(BuildContext context, PlanTier tier) async {
  final store = SaaSStore.instance;
  final workspace = store.activeWorkspace;
  final cardCtrl = TextEditingController(text: '4242 4242 4242 4242');
  final nameCtrl = TextEditingController();

  final activated = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Upgrade ${workspace.name} → ${tier.label}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '\$${tier.priceMonthlyUsd}/workspace/month · cancel anytime.\n'
            'Demo checkout — no real card is charged.',
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: cardCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Card number',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.credit_card),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Name on card',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final digits = cardCtrl.text.replaceAll(RegExp(r'\D'), '');
            if (digits.length < 12) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(
                    content: Text('Please enter a valid card number.')),
              );
              return;
            }
            Navigator.of(ctx).pop(true);
          },
          child: Text('Pay \$${tier.priceMonthlyUsd}'),
        ),
      ],
    ),
  );

  if (activated == true && context.mounted) {
    store.setPlan(workspace.id, tier);
    store.recordEvent(
      AnalyticsEventType.qrCreated,
      workspaceId: workspace.id,
      metadata: {'billing': 'upgraded_to_${tier.name}'},
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${workspace.name} is now on ${tier.label} 🎉 '
          '(demo billing — connect Stripe in production)',
        ),
      ),
    );
  }
  cardCtrl.dispose();
  nameCtrl.dispose();
}
