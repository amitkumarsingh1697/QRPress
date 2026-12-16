import 'package:flutter/material.dart';

import 'screens/home_screen.dart';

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
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
