import 'package:flutter/material.dart';

import '../services/app_config.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/design_widgets.dart';

/// Premium login / sign-up gate.
///
/// Supabase mode: email + password (or email OTP via sign-up flow).
/// Local demo mode: username or email + password against on-device
/// accounts, with a seeded admin (see `AppConfig`).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _auth = AuthService.instance;

  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _isSignUp = false;
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  bool get _supabase => _auth.isSupabaseMode;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  String _cleanError(Object e) =>
      e.toString().replaceFirst('Exception: ', '').trim();

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_isSignUp) {
        await _auth.register(
          displayName: _nameCtrl.text,
          username: _supabase ? _emailCtrl.text : _usernameCtrl.text,
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
      } else {
        final identifier =
            _supabase ? _emailCtrl.text : _usernameOrEmail();
        await _auth.login(identifier, _passwordCtrl.text);
      }
      // AuthGate in main() swaps this screen for HomeScreen on success.
    } catch (e) {
      if (mounted) setState(() => _error = _cleanError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _usernameOrEmail() {
    final u = _usernameCtrl.text.trim();
    return u.isNotEmpty ? u : _emailCtrl.text.trim();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: MeshBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const QrPressLogo(size: 84),
                  const SizedBox(height: 18),
                  Text(
                    'QRPress',
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Generate QR codes. Print them anywhere.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 26),
                  PremiumCard(
                    gradientBorder: true,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _isSignUp ? 'Create your account' : 'Welcome back',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isSignUp
                              ? 'Start free — upgrade when your store grows.'
                              : 'Sign in to your workspace.',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 18),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(
                                value: false, label: Text('Sign in')),
                            ButtonSegment(
                                value: true, label: Text('Create account')),
                          ],
                          selected: {_isSignUp},
                          onSelectionChanged: (s) => setState(() {
                            _isSignUp = s.first;
                            _error = null;
                          }),
                        ),
                        const SizedBox(height: 18),
                        if (_isSignUp) ...[
                          _field(
                            controller: _nameCtrl,
                            label: 'Full name / store name',
                            icon: Icons.person_outline,
                          ),
                          const SizedBox(height: 12),
                          if (!_supabase)
                            _field(
                              controller: _usernameCtrl,
                              label: 'Username',
                              icon: Icons.alternate_email,
                            ),
                          if (!_supabase) const SizedBox(height: 12),
                        ],
                        if (_supabase || _isSignUp)
                          _field(
                            controller: _emailCtrl,
                            label: 'Email',
                            icon: Icons.mail_outline,
                            keyboard: TextInputType.emailAddress,
                          )
                        else
                          _field(
                            controller: _usernameCtrl,
                            label: 'Username or email',
                            icon: Icons.person_outline,
                          ),
                        const SizedBox(height: 12),
                        _field(
                          controller: _passwordCtrl,
                          label: 'Password',
                          icon: Icons.lock_outline,
                          obscure: _obscure,
                          suffix: IconButton(
                            icon: Icon(_obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD92D20)
                                  .withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: const Color(0xFFD92D20)
                                      .withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline,
                                    color: Color(0xFFD92D20), size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(_error!,
                                      style: const TextStyle(
                                          color: Color(0xFFD92D20),
                                          fontSize: 13)),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        GradientButton(
                          label: _busy
                              ? 'Please wait…'
                              : _isSignUp
                                  ? 'Create account'
                                  : 'Sign in',
                          icon: _isSignUp
                              ? Icons.person_add_outlined
                              : Icons.login,
                          onPressed: _busy ? null : _submit,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _supabase
                              ? 'Secured by Supabase Auth · your workspaces sync to the cloud'
                              : 'Local-first demo — accounts live on this device until Supabase is connected',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 12, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (!_supabase) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.amber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: AppColors.amber.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.admin_panel_settings_outlined,
                              color: AppColors.amber),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Demo admin — user: ${AppConfig.adminUsername} · password: ${AppConfig.adminPassword}\n'
                              'All features unlocked. Override via ADMIN_PASSWORD, or connect Supabase for real accounts.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboard,
    bool obscure = false,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      obscureText: obscure,
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixIcon: suffix,
      ),
    );
  }
}
