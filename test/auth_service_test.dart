import 'package:flutter_test/flutter_test.dart';
import 'package:qrpress/models/saas_models.dart';
import 'package:qrpress/services/app_config.dart';
import 'package:qrpress/services/auth_service.dart';
import 'package:qrpress/services/saas_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthService (local demo mode)', () {
    late AuthService auth;
    late SaaSStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      auth = AuthService.instance;
      store = SaaSStore.instance;
      await auth.resetForTesting();
      await store.resetForTesting();
      await store.init();
      await auth.init();
    });

    test('seeds an admin who can sign in with all features (Team)', () async {
      expect(auth.isSupabaseMode, isFalse);
      expect(auth.localUsers.single.isAdmin, isTrue);

      await auth.login(AppConfig.adminUsername, AppConfig.adminPassword);
      expect(auth.currentUser?.isAdmin, isTrue);
      expect(auth.currentRole, AuthRole.admin);
      expect(auth.currentUser?.canAccessAdminConsole, isTrue);
      expect(auth.currentUser?.planTier, PlanTier.team);
      // Admin login applies the Team plan to the active workspace.
      expect(store.activePlan, PlanTier.team);
      expect(store.canCreateMore(), isTrue);
    });

    test('wrong password is rejected', () async {
      expect(
        () => auth.login(AppConfig.adminUsername, 'wrong-password'),
        throwsA(predicate((e) => e.toString().contains('Invalid'))),
      );
      expect(auth.isLoggedIn, isFalse);
    });

    test('register creates a Free user; duplicates are rejected', () async {
      await auth.register(
        displayName: 'Priya Store',
        username: 'priya',
        email: 'priya@store.example',
        password: 'secret1',
      );
      expect(auth.currentUser?.username, 'priya');
      expect(auth.currentUser?.isAdmin, isFalse);
      expect(auth.currentRole, AuthRole.user);
      expect(auth.currentUser?.canAccessAdminConsole, isFalse);
      expect(auth.isAdmin, isFalse);
      expect(store.activePlan, PlanTier.free);

      await auth.logout();
      expect(
        () => auth.register(
          displayName: 'Copy',
          username: 'priya',
          email: 'other@store.example',
          password: 'secret1',
        ),
        throwsA(predicate((e) => e.toString().contains('exists'))),
      );
    });

    test('admin can change a user plan and promote them', () async {
      await auth.register(
        displayName: 'Rahul',
        username: 'rahul',
        email: 'rahul@shop.example',
        password: 'secret1',
      );
      await auth.logout();

      await auth.login(AppConfig.adminUsername, AppConfig.adminPassword);
      await auth.setLocalAccountPlan('rahul', PlanTier.pro);
      await auth.setLocalAccountAdmin('rahul', true);

      final rahul =
          auth.localUsers.firstWhere((u) => u.username == 'rahul');
      expect(rahul.planTier, PlanTier.team); // admins are effective-Team
      expect(rahul.isAdmin, isTrue);

      // Admin cannot delete themselves / the seeded admin.
      await expectLater(
        auth.deleteLocalAccount(AppConfig.adminUsername),
        throwsA(predicate(
            (e) => e.toString().contains('cannot delete'))),
      );
      expect(auth.localUsers.any((u) => u.isAdmin), isTrue);
    });
  });
}
