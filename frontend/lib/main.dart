import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'screens/intro_page.dart';

void main() {
  runApp(const PestPredictionApp());
}

/// The root widget of the Flutter Application.
class PestPredictionApp extends StatelessWidget {
  const PestPredictionApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Injecting Outfit font onto the entire material layout
    final textTheme = GoogleFonts.outfitTextTheme(Theme.of(context).textTheme);

    return MaterialApp(
      title: 'Agri Pest Prediction',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF50C878), 
          primary: const Color(0xFF50C878),
          surface: const Color(0xFFF1F8F4), // Pastel Green base surface
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF1F8F4),
        textTheme: textTheme,
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          foregroundColor: Color(0xFF2E4F39),
        ),
      ),
      themeMode: ThemeMode.light, // Locked to light for optimum pastel visuals
      home: const IntroPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}
