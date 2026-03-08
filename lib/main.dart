import 'package:flutter/material.dart';
import 'screens/app_scaffold.dart';

void main() {
  runApp(const SzamlazoApp());
}

class SzamlazoApp extends StatelessWidget {
  const SzamlazoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Szamlazo - NAV Online Számla',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D32),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const AppScaffold(),
    );
  }
}
