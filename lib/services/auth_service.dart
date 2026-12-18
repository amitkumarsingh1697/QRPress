import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../models/saas_models.dart';
import 'app_config.dart';
import 'saas_store.dart';

/// Authorization roles. Authentication proves identity first (password /
/// Supabase session); the role — derived server-side in production
/// (`profiles.is_admin`, RLS-enforced), never from client-editable
/// metadata — then decides what the user may access.
enum AuthRole { admin, user }

/// The signed-in user as the UI sees it (either auth backend).
class AuthUser {
  const AuthUser({
    required this.id,
    required this.displayName,
    required this.email,
    this.username,
    required this.isAdmin,
    this.planTier,
    this.createdAt,
    this.lastLoginAt,
  });

  final String id;
  final String displayName;
  final String email;
  final String? username;
  final bool isAdmin;

  /// Plan for local accounts (admins always effective-Team).
  final PlanTier? planTier;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;

  String get label => username ?? email;

  /// Authorization role resolved from the authenticated credential.
  AuthRole get role => isAdmin ? AuthRole.admin : AuthRole.user;

  bool get canAccessAdminConsole => role == AuthRole.admin;
}

/// Device-local account record (demo mode; salted SHA-256, never plaintext).
class _LocalAccount {
  _LocalAccount({
    required this.id,
    required this.username,
    required this.email,
    required this.displayName,
    required this.salt,
    required this.passwordHash,
    required this.isAdmin,
    required this.planTier,
    required this.createdAt,
    this.lastLoginAt,
  });

  String id;
  String username;
  String email;
  String displayName;
  String salt;
  String passwordHash;
  bool isAdmin;
  PlanTier planTier;
  DateTime createdAt;
  DateTime? lastLoginAt;

  AuthUser toAuthUser() => AuthUser(
        id: id,
        displayName: displayName,
        email: email,
        username: username,
        isAdmin: isAdmin,
        planTier: isAdmin ? PlanTier.team : planTier,
        createdAt: createdAt,
        lastLoginAt: lastLoginAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'email': email,
        'displayName': displayName,
        'salt': salt,
        'passwordHash': passwordHash,
        'isAdmin': isAdmin,
        'planTier': planTier.name,
        'createdAt': createdAt.toIso8601String(),
        'lastLoginAt': lastLoginAt?.toIso8601String(),
      };

  factory _LocalAccount.fromJson(Map<String, dynamic> json) => _LocalAccount(
        id: json['id'] as String? ?? '',
        username: json['username'] as String? ?? '',
        email: json['email'] as String? ?? '',
        displayName: json['displayName'] as String? ?? '',
        salt: json['salt'] as String? ?? '',
        passwordHash: json['passwordHash'] as String? ?? '',
        isAdmin: json['isAdmin'] as bool? ?? false,
        planTier: PlanTier.fromName(json['planTier'] as String?),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        lastLoginAt: DateTime.tryParse(json['lastLoginAt'] as String? ?? ''),
      );
}

/// Authentication for QRPress.
///
/// * **Supabase mode** (URL + anon key configured): real accounts via
///   Supabase Auth; admin rights come from `profiles.is_admin` (server
///   side, set in the dashboard) or the `ADMIN_EMAIL` allowlist —
///   never from client-editable metadata.
/// * **Local mode** (no Supabase config): on-device accounts in
///   SharedPreferences with a seeded admin (`ADMIN_USERNAME` /
///   `ADMIN_PASSWORD`, defaults for demo). Perfect for trying the
///   product; switch to Supabase mode for real multi-user data.
class AuthService extends ChangeNotifier {
  AuthService._();

  static final AuthService instance = AuthService._();

  static const _accountsKey = 'local_accounts_v1';
  static const _sessionKey = 'auth_session_v1';

  bool _initialized = false;
  bool _supabaseMode = false;
  bool get isSupabaseMode => _supabaseMode;

  AuthUser? _currentUser;
  AuthUser? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;

  /// RBAC check used by every admin-gated surface. False unless the
  /// authenticated credential carries the admin role.
  bool get isAdmin => _currentUser?.role == AuthRole.admin;
  AuthRole get currentRole => _currentUser?.role ?? AuthRole.user;

  List<_LocalAccount> _accounts = [];
  List<AuthUser> get localUsers =>
      _accounts.map((a) => a.toAuthUser()).toList();

  supabase.SupabaseClient? get _sb =>
      _supabaseMode ? supabase.Supabase.instance.client : null;

  static String _hash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt::$password')).toString();

  static String _newSalt() {
    final rnd = Random.secure();
    return List.generate(16, (_) => rnd.nextInt(256).toRadixString(16)
            .padLeft(2, '0'))
        .join();
  }

  // -------------------------------------------------------------------- init

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    if (AppConfig.hasSupabase) {
      try {
        await supabase.Supabase.initialize(
          url: AppConfig.supabaseUrl,
          anonKey: AppConfig.supabaseAnonKey,
        );
        _supabaseMode = true;
        _sb!.auth.onAuthStateChange.listen((_) => _refreshSupabaseUser());
        await _refreshSupabaseUser();
        return;
      } catch (e) {
        debugPrint('Supabase init failed, falling back to local auth: $e');
        _supabaseMode = false;
      }
    }

    await _initLocal();
  }

  Future<void> _refreshSupabaseUser() async {
    final user = _sb?.auth.currentUser;
    if (user == null) {
      _currentUser = null;
      notifyListeners();
      return;
    }
    var admin = AppConfig.isAdminEmail(user.email);
    String? displayName;
    try {
      final row = await _sb!
          .from('profiles')
          .select('display_name, is_admin')
          .eq('id', user.id)
          .maybeSingle();
      if (row != null) {
        displayName = row['display_name'] as String?;
        admin = admin || (row['is_admin'] as bool? ?? false);
      }
      await _sb!
          .from('profiles')
          .update({'last_seen_at': DateTime.now().toIso8601String()}).eq(
              'id', user.id);
    } catch (_) {
      // Profile row may not exist yet (trigger pending) — non-fatal.
    }
    _currentUser = AuthUser(
      id: user.id,
      displayName: displayName ??
          (user.email?.split('@').first ?? 'User'),
      email: user.email ?? '',
      isAdmin: admin,
    );
    notifyListeners();
  }

  Future<void> _initLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_accountsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _accounts = (jsonDecode(raw) as List)
            .map((e) => _LocalAccount.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        _accounts = [];
      }
    }
    if (_accounts.isEmpty) {
      final salt = _newSalt();
      _accounts = [
        _LocalAccount(
          id: 'admin',
          username: AppConfig.adminUsername,
          email: 'admin@qrpress.local',
          displayName: 'Administrator',
          salt: salt,
          passwordHash: _hash(salt, AppConfig.adminPassword),
          isAdmin: true,
          planTier: PlanTier.team,
          createdAt: DateTime.now(),
        ),
      ];
      await _saveAccounts();
    }
    final sessionUsername = prefs.getString(_sessionKey);
    if (sessionUsername != null) {
      for (final a in _accounts) {
        if (a.username == sessionUsername) {
          _currentUser = a.toAuthUser();
          break;
        }
      }
    }
    notifyListeners();
    if (_currentUser != null) await _applyLocalPlan();
  }

  Future<void> _saveAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _accountsKey,
      jsonEncode(_accounts.map((a) => a.toJson()).toList()),
    );
  }

  Future<void> _applyLocalPlan() async {
    final user = _currentUser;
    if (user == null || _supabaseMode) return;
    final store = SaaSStore.instance;
    await store.init();
    store.setPlan(
      store.activeWorkspace.id,
      user.isAdmin ? PlanTier.team : (user.planTier ?? PlanTier.free),
    );
  }

  // ------------------------------------------------------------------- login

  Future<void> login(String identifier, String password) async {
    if (password.length < 6) {
      throw Exception('Password must be at least 6 characters.');
    }
    if (_supabaseMode) {
      try {
        await _sb!.auth.signInWithPassword(
          email: identifier.trim(),
          password: password,
        );
      } on supabase.AuthException catch (e) {
        throw Exception(e.message);
      }
      await _refreshSupabaseUser();
      if (_currentUser == null) {
        throw Exception('Login failed — please try again.');
      }
      return;
    }

    final idf = identifier.trim().toLowerCase();
    _LocalAccount? found;
    for (final a in _accounts) {
      if (a.username.toLowerCase() == idf ||
          a.email.toLowerCase() == idf) {
        found = a;
        break;
      }
    }
    if (found == null || found.passwordHash != _hash(found.salt, password)) {
      throw Exception('Invalid username/email or password.');
    }
    found.lastLoginAt = DateTime.now();
    await _saveAccounts();
    _currentUser = found.toAuthUser();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, found.username);
    notifyListeners();
    await _applyLocalPlan();
  }

  Future<void> register({
    required String displayName,
    required String username,
    required String email,
    required String password,
  }) async {
    if (password.length < 6) {
      throw Exception('Password must be at least 6 characters.');
    }
    if (_supabaseMode) {
      try {
        final res = await _sb!.auth.signUp(
          email: email.trim(),
          password: password,
          data: {'display_name': displayName.trim()},
        );
        if (res.session == null) {
          throw Exception(
              'Account created — check your email to confirm, then sign in.');
        }
      } on supabase.AuthException catch (e) {
        throw Exception(e.message);
      }
      await _refreshSupabaseUser();
      return;
    }

    final uname = username.trim();
    final mail = email.trim().toLowerCase();
    if (uname.isEmpty || mail.isEmpty) {
      throw Exception('Username and email are required.');
    }
    final clash = _accounts.any(
      (a) =>
          a.username.toLowerCase() == uname.toLowerCase() ||
          a.email.toLowerCase() == mail,
    );
    if (clash) {
      throw Exception('An account with that username or email exists.');
    }
    final salt = _newSalt();
    final account = _LocalAccount(
      id: 'local_${DateTime.now().microsecondsSinceEpoch}',
      username: uname,
      email: mail,
      displayName:
          displayName.trim().isEmpty ? uname : displayName.trim(),
      salt: salt,
      passwordHash: _hash(salt, password),
      isAdmin: false,
      planTier: PlanTier.free,
      createdAt: DateTime.now(),
    );
    _accounts.add(account);
    await _saveAccounts();
    await login(uname, password);
  }

  Future<void> logout() async {
    if (_supabaseMode) {
      try {
        await _sb!.auth.signOut();
      } catch (_) {}
    } else {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionKey);
    }
    _currentUser = null;
    notifyListeners();
  }

  // ------------------------------------------------------------ admin (local)

  _LocalAccount? _byUsername(String username) {
    for (final a in _accounts) {
      if (a.username == username) return a;
    }
    return null;
  }

  Future<void> setLocalAccountPlan(String username, PlanTier tier) async {
    final account = _byUsername(username);
    if (account == null) return;
    account.planTier = tier;
    await _saveAccounts();
    if (_currentUser?.username == username) {
      _currentUser = account.toAuthUser();
      notifyListeners();
      await _applyLocalPlan();
    }
  }

  Future<void> setLocalAccountAdmin(String username, bool value) async {
    final account = _byUsername(username);
    if (account == null || account.id == 'admin') return;
    account.isAdmin = value;
    await _saveAccounts();
    if (_currentUser?.username == username) {
      _currentUser = account.toAuthUser();
      notifyListeners();
      await _applyLocalPlan();
    }
  }

  Future<void> deleteLocalAccount(String username) async {
    if (username == _currentUser?.username) {
      throw Exception('You cannot delete the account you are signed in with.');
    }
    final account = _byUsername(username);
    if (account == null || account.id == 'admin') return;
    _accounts.remove(account);
    await _saveAccounts();
    notifyListeners();
  }

  @visibleForTesting
  Future<void> resetForTesting() async {
    _accounts = [];
    _currentUser = null;
    _initialized = false;
    _supabaseMode = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accountsKey);
    await prefs.remove(_sessionKey);
  }
}
