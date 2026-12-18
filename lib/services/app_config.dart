/// Compile-time configuration via `--dart-define`.
///
/// Production (Vercel): set `SUPABASE_URL`, `SUPABASE_ANON_KEY` and
/// `ADMIN_EMAIL` in the Vercel environment — the build script forwards
/// them. The admin *password* never lives here: in Supabase mode the
/// admin signs in like any user (password hashed by Supabase Auth) and
/// is recognised by `profiles.is_admin` / the `ADMIN_EMAIL` allowlist.
///
/// Local demo mode only (no Supabase values): a device-local admin
/// account is seeded from `ADMIN_USERNAME` / `ADMIN_PASSWORD`
/// (defaults below — override with your own strong values, and never
/// rely on local mode for real multi-user data).
abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Email(s) granted admin UI access in Supabase mode (comma-separated).
  /// The matching user should also have `profiles.is_admin = true`
  /// (set it in the Supabase table editor) so RLS admin policies apply.
  static const adminEmail = String.fromEnvironment('ADMIN_EMAIL');

  /// Local-demo admin credentials (used only when Supabase is absent).
  static const adminUsername =
      String.fromEnvironment('ADMIN_USERNAME', defaultValue: 'admin');
  static const adminPassword =
      String.fromEnvironment('ADMIN_PASSWORD', defaultValue: 'qrpress-admin');

  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static bool isAdminEmail(String? email) {
    if (email == null || adminEmail.trim().isEmpty) return false;
    final target = email.trim().toLowerCase();
    return adminEmail
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .contains(target);
  }
}
