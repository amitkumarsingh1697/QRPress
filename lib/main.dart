import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const QrPrinterApp());
}

/// QRPress — generate QR codes and print them on any printer:
/// system/AirPrint printers, Bluetooth thermal printers, and Wi-Fi
/// network thermal printers.
class QrPrinterApp extends StatelessWidget {
  const QrPrinterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QRPress',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
    );
  }
}
