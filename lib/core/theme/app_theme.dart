import 'package:flutter/material.dart';

class AppTheme {
  // Colors
  static const Color bgDeep = Color(0xFF0E0F1A);
  static const Color bgCard = Color(0xFF1B1D2E);
  static const Color bgCardLight = Color(0xFF252741);
  static const Color accentPurple = Color(0xFF8B5CF6);
  static const Color accentPurpleLight = Color(0xFFA78BFA);
  static const Color accentCyan = Color(0xFF22D3EE);
  static const Color accentGreen = Color(0xFF10B981);
  static const Color accentOrange = Color(0xFFF59E0B);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);
  static const Color borderColor = Color(0xFF2D2F45);
  static const Color errorRed = Color(0xFFEF4444);
  static const Color successGreen = Color(0xFF22C55E);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF8B5CF6), Color(0xFF06B6D4)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient purpleGradient = LinearGradient(
    colors: [Color(0xFF7C3AED), Color(0xFF8B5CF6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient bgGradient = LinearGradient(
    colors: [Color(0xFF0E0F1A), Color(0xFF141628)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient cardGradient = LinearGradient(
    colors: [Color(0xFF1B1D2E), Color(0xFF252741)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDeep,
      fontFamily: 'Poppins',
      colorScheme: const ColorScheme.dark(
        primary: accentPurple,
        secondary: accentCyan,
        surface: bgCard,
        background: bgDeep,
        error: errorRed,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgDeep,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: textPrimary),
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          fontFamily: 'Poppins',
        ),
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(color: textPrimary, fontFamily: 'Poppins'),
        displayMedium: TextStyle(color: textPrimary, fontFamily: 'Poppins'),
        bodyLarge: TextStyle(color: textPrimary, fontFamily: 'Poppins'),
        bodyMedium: TextStyle(color: textSecondary, fontFamily: 'Poppins'),
        labelLarge: TextStyle(color: textPrimary, fontFamily: 'Poppins'),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentPurple,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(50),
          ),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            fontFamily: 'Poppins',
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: accentPurple, width: 2),
        ),
        hintStyle: const TextStyle(color: textMuted),
        labelStyle: const TextStyle(color: textSecondary),
      ),
    );
  }
}

// Neon glow box decoration
BoxDecoration glowDecoration({
  Color glowColor = AppTheme.accentPurple,
  double blurRadius = 20,
  Color? bgColor,
  double borderRadius = 16,
}) {
  return BoxDecoration(
    color: bgColor ?? AppTheme.bgCard,
    borderRadius: BorderRadius.circular(borderRadius),
    border: Border.all(color: glowColor.withOpacity(0.3), width: 1),
    boxShadow: [
      BoxShadow(
        color: glowColor.withOpacity(0.15),
        blurRadius: blurRadius,
        spreadRadius: 0,
      ),
    ],
  );
}
