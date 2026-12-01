import 'package:flutter/material.dart';

import 'ui/login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CercanoOrienteApp());
}

class CercanoOrienteApp extends StatelessWidget {
  const CercanoOrienteApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xff087e8b),
      brightness: Brightness.light,
    );
    return MaterialApp(
      title: 'Cercano Oriente',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xfff7fbff),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xfff7fbff),
          foregroundColor: Color(0xff123047),
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 2,
          shadowColor: Color(0x220087a7),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
            side: BorderSide(color: Color(0xffd6b36a), width: 1.1),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: ButtonStyle(
            side: WidgetStatePropertyAll(BorderSide(color: Color(0xffd6b36a), width: 1.2)),
            foregroundColor: WidgetStatePropertyAll(Color(0xff087e8b)),
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(),
        ),
      ),
      home: const LoginPage(),
    );
  }
}
