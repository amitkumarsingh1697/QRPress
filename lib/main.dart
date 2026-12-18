import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'services/saas_store.dart';
import 'services/sync_service.dart';
import 'theme/app_theme.dart';
import 'widgets/design_widgets.dart';

void main() {
  runApp(const QrPrinterApp());
}

/// QRPress — generate QR codes and print them on any printer:
/// system/AirPrint printers, Bluetooth thermal printers, and Wi-Fi
/// network thermal printers.
///
/// Starts behind an auth gate: Supabase Auth when configured
/// (`SUPABASE_URL`/`SUPABASE_ANON_KEY`), otherwise on-device accounts
/// with a seeded admin. See `services/auth_service.dart`.
class QrPrinterApp extends StatefulWidget {
  const QrPrinterApp({super.key});

  @override
  State<QrPrinterApp> createState() => _QrPrinterAppState();
}

class _QrPrinterAppState extends State<QrPrinterApp> {
  final _auth = AuthService.instance;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
    _init();
  }

  void _onAuthChanged() {
    if (mounted) setState(() {});
    // Fire-and-forget cloud sync right after a Supabase sign-in.
    if (_auth.isSupabaseMode && _auth.isLoggedIn) {
      SyncService.syncAll();
    }
  }

  Future<void> _init() async {
    await _auth.init();
    await SaaSStore.instance.init();
    if (_auth.isSupabaseMode && _auth.isLoggedIn) {
      await SyncService.syncAll();
    }
    if (mounted) setState(() => _ready = true);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QRPress',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: !_ready
          ? const _SplashScreen()
          : (_auth.isLoggedIn ? const HomeScreen() : const LoginScreen()),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: MeshBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QrPressLogo(size: 88),
              SizedBox(height: 28),
              CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
