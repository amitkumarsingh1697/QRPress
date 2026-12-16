import 'package:flutter_test/flutter_test.dart';
import 'package:qrpress/models/saas_models.dart';
import 'package:qrpress/services/batch_service.dart';
import 'package:qrpress/services/saas_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BatchService.parse', () {
    test('parses pipe, CSV and payload-only lines; skips comments', () {
      final items = BatchService.parse('''
# catalogue export
Denim Jacket | https://store.example/p/1
Cotton Tee,https://store.example/p/2
https://store.example/p/3

''');
      expect(items, hasLength(3));
      expect(items[0].caption, 'Denim Jacket');
      expect(items[0].payload, 'https://store.example/p/1');
      expect(items[1].caption, 'Cotton Tee');
      expect(items[2].caption, 'https://store.example/p/3');
      expect(items[0].inferredType.name, 'url');
    });

    test('chunk splits into label-sheet pages', () {
      final items = List.generate(
          7, (i) => BatchItem(caption: 'L$i', payload: 'p$i'));
      final pages = BatchService.chunk(items, 3);
      expect(pages.map((p) => p.length), [3, 3, 1]);
    });
  });

  group('PlanLimits', () {
    test('free is tightly capped, team is not', () {
      expect(PlanLimits.of(PlanTier.free).monthlyCreations, 50);
      expect(PlanLimits.of(PlanTier.free).logoEmbedding, isFalse);
      expect(PlanLimits.of(PlanTier.team).monthlyCreations, -1);
      expect(PlanLimits.of(PlanTier.team).apiAccess, isTrue);
      expect(PlanLimits.of(PlanTier.pro).brandProfile, isTrue);
    });
  });

  group('SaaSStore (local-first)', () {
    late SaaSStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = SaaSStore.instance;
      await store.resetForTesting();
      await store.init();
    });

    test('seeds a personal retail workspace on Free', () async {
      expect(store.isLoaded, isTrue);
      expect(store.activeWorkspace.id, 'personal');
      expect(store.activePlan, PlanTier.free);
      expect(store.activeMembers.single.role, WorkspaceRole.owner);
    });

    test('creation limit blocks after monthly quota', () async {
      final ws = store.activeWorkspace;
      for (var i = 0; i < 50; i++) {
        store.recordEvent(AnalyticsEventType.qrCreated, workspaceId: ws.id);
      }
      expect(store.canCreateMore(ws.id), isFalse);
      store.setPlan(ws.id, PlanTier.team);
      expect(store.canCreateMore(ws.id), isTrue);
    });

    test('workspaces isolate events; switching restores counts', () async {
      final personal = store.activeWorkspace.id;
      store.recordEvent(AnalyticsEventType.qrPrinted, workspaceId: personal);
      final second = store.createWorkspace('Branch 2', 'Retail');
      expect(store.activeWorkspace.id, second.id);
      expect(store.countEvents(second.id, AnalyticsEventType.qrPrinted), 0);
      store.switchWorkspace(personal);
      expect(store.countEvents(personal, AnalyticsEventType.qrPrinted), 1);
    });

    test('batch limit respects plan', () async {
      final ws = store.activeWorkspace;
      expect(store.canBatch(ws.id, 25), isTrue);
      expect(store.canBatch(ws.id, 26), isFalse);
      store.setPlan(ws.id, PlanTier.pro);
      expect(store.canBatch(ws.id, 500), isTrue);
    });

    test('api keys are prefixed and revocable; analytics CSV exports',
        () async {
      final ws = store.activeWorkspace;
      final key = store.generateApiKey(ws.id, 'POS counter');
      expect(key.key, startsWith('qp_live_'));
      expect(store.apiKeysOf(ws.id), hasLength(1));
      store.recordEvent(AnalyticsEventType.qrPrinted,
          workspaceId: ws.id, metadata: {'destination': 'bluetooth'});
      expect(store.analyticsCsv(ws.id), contains('qrPrinted'));
      store.revokeApiKey(ws.id, key.id);
      expect(store.apiKeysOf(ws.id), isEmpty);
    });

    test('team seats are enforced', () async {
      final ws = store.activeWorkspace;
      expect(store.canAddMember(ws.id), isFalse); // Free = 1 seat, owner used
      store.setPlan(ws.id, PlanTier.pro);
      expect(store.canAddMember(ws.id), isTrue);
      store.inviteMember(
          ws.id, 'manager@store.example', WorkspaceRole.admin);
      expect(store.activeMembers, hasLength(2));
      expect(store.activeMembers.last.status, 'invited');
    });
  });
}
