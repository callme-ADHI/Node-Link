// theme/luxury_theme.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Luxury theme definitions for NodeLink 2
/// Features premium dark mode with gold accents and elegant light mode
class LuxuryTheme {
  // Color constants
  static const Color _goldAccent = Color(0xFFD4AF37);
  static const Color _deepBlack = Color(0xFF0A0A0A);
  static const Color _charcoal = Color(0xFF1A1A1A);
  static const Color _darkGray = Color(0xFF2A2A2A);
  static const Color _white = Color(0xFFFFFFFF);
  static const Color _lightSurface = Color(0xFFFFFFFF);

  /// Premium dark theme with gold accents
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,

      // Color scheme
      colorScheme: const ColorScheme.dark(
        primary: _goldAccent,
        primaryContainer: Color(0xFF2A2416),
        secondary: Color(0xFFB8860B),
        secondaryContainer: Color(0xFF221B0A),
        surface: _charcoal,
        error: Color(0xFFFF4444),
        onPrimary: _deepBlack,
        onSecondary: _deepBlack,
        onSurface: _white,
        onError: _white,
        outline: Color(0xFF4A4A4A),
        shadow: Color(0x40000000),
      ),

      // App bar theme
      appBarTheme: const AppBarTheme(
        backgroundColor: _charcoal,
        foregroundColor: _white,
        elevation: 8,
        shadowColor: Color(0x40D4AF37),
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: _goldAccent,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
      ),

      // Card theme
      cardTheme: CardThemeData(
        color: _charcoal,
        shadowColor: const Color(0x40D4AF37),
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _goldAccent.withValues(alpha: 0.2), width: 1),
        ),
      ),

      // Elevated button theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: _goldAccent,
          foregroundColor: _deepBlack,
          elevation: 8,
          shadowColor: const Color(0x60D4AF37),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),

      // Text button theme
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: _goldAccent,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
          ),
        ),
      ),

      // Input decoration theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _darkGray,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _goldAccent.withValues(alpha: 0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _goldAccent.withValues(alpha: 0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _goldAccent, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFF4444)),
        ),
        labelStyle: TextStyle(color: _goldAccent.withValues(alpha: 0.8)),
        hintStyle: TextStyle(color: _white.withValues(alpha: 0.5)),
        prefixIconColor: _goldAccent,
        suffixIconColor: _goldAccent,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),

      // Floating action button theme
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: _goldAccent,
        foregroundColor: _deepBlack,
        elevation: 12,
        shape: CircleBorder(),
      ),

      // Tab bar theme
      tabBarTheme: TabBarThemeData(
        labelColor: _goldAccent,
        unselectedLabelColor: _white.withValues(alpha: 0.7),
        indicatorColor: _goldAccent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          letterSpacing: 0.5,
        ),
      ),

      // List tile theme
      listTileTheme: const ListTileThemeData(
        textColor: _white,
        iconColor: _goldAccent,
        tileColor: _charcoal,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),

      // Typography
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          color: _goldAccent,
          fontSize: 57,
          fontWeight: FontWeight.bold,
          letterSpacing: -0.25,
        ),
        displayMedium: TextStyle(
          color: _goldAccent,
          fontSize: 45,
          fontWeight: FontWeight.bold,
          letterSpacing: 0,
        ),
        displaySmall: TextStyle(
          color: _goldAccent,
          fontSize: 36,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        headlineLarge: TextStyle(
          color: _white,
          fontSize: 32,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        headlineMedium: TextStyle(
          color: _white,
          fontSize: 28,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        headlineSmall: TextStyle(
          color: _white,
          fontSize: 24,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        titleLarge: TextStyle(
          color: _white,
          fontSize: 22,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
        titleMedium: TextStyle(
          color: _white,
          fontSize: 16,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.15,
        ),
        titleSmall: TextStyle(
          color: _goldAccent,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
        bodyLarge: TextStyle(
          color: _white,
          fontSize: 16,
          fontWeight: FontWeight.normal,
          letterSpacing: 0.5,
        ),
        bodyMedium: TextStyle(
          color: _white,
          fontSize: 14,
          fontWeight: FontWeight.normal,
          letterSpacing: 0.25,
        ),
        bodySmall: TextStyle(
          color: _white,
          fontSize: 12,
          fontWeight: FontWeight.normal,
          letterSpacing: 0.4,
        ),
        labelLarge: TextStyle(
          color: _goldAccent,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
        labelMedium: TextStyle(
          color: _goldAccent,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.5,
        ),
        labelSmall: TextStyle(
          color: _goldAccent,
          fontSize: 11,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  /// Elegant light theme with gold accents
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,

      // Color scheme
      colorScheme: const ColorScheme.light(
        primary: _goldAccent,
        primaryContainer: Color(0xFFFFF8E7),
        secondary: Color(0xFFB8860B),
        secondaryContainer: Color(0xFFFFF4D6),
        surface: _lightSurface,
        error: Color(0xFFD32F2F),
        onPrimary: _deepBlack,
        onSecondary: _deepBlack,
        onSurface: _deepBlack,
        onError: _white,
        outline: Color(0xFFE0E0E0),
        shadow: Color(0x20000000),
      ),

      // App bar theme
      appBarTheme: const AppBarTheme(
        backgroundColor: _lightSurface,
        foregroundColor: _deepBlack,
        elevation: 4,
        shadowColor: Color(0x20D4AF37),
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: _goldAccent,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
        ),
      ),

      // Card theme
      cardTheme: CardThemeData(
        color: _lightSurface,
        shadowColor: const Color(0x20D4AF37),
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _goldAccent.withValues(alpha: 0.2), width: 1),
        ),
      ),

      // Elevated button theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: _goldAccent,
          foregroundColor: _deepBlack,
          elevation: 4,
          shadowColor: const Color(0x40D4AF37),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),

      // Text button theme
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: _goldAccent,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
          ),
        ),
      ),

      // Input decoration theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF5F5F5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _goldAccent.withValues(alpha: 0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _goldAccent.withValues(alpha: 0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _goldAccent, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD32F2F)),
        ),
        labelStyle: TextStyle(color: _goldAccent.withValues(alpha: 0.8)),
        hintStyle: TextStyle(color: _deepBlack.withValues(alpha: 0.5)),
        prefixIconColor: _goldAccent,
        suffixIconColor: _goldAccent,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),

      // Floating action button theme
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: _goldAccent,
        foregroundColor: _deepBlack,
        elevation: 6,
        shape: CircleBorder(),
      ),

      // Tab bar theme
      tabBarTheme: TabBarThemeData(
        labelColor: _goldAccent,
        unselectedLabelColor: _deepBlack.withValues(alpha: 0.7),
        indicatorColor: _goldAccent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          letterSpacing: 0.5,
        ),
      ),

      // List tile theme
      listTileTheme: const ListTileThemeData(
        textColor: _deepBlack,
        iconColor: _goldAccent,
        tileColor: _lightSurface,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),

      // Typography
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          color: _goldAccent,
          fontSize: 57,
          fontWeight: FontWeight.bold,
          letterSpacing: -0.25,
        ),
        displayMedium: TextStyle(
          color: _goldAccent,
          fontSize: 45,
          fontWeight: FontWeight.bold,
          letterSpacing: 0,
        ),
        displaySmall: TextStyle(
          color: _goldAccent,
          fontSize: 36,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        headlineLarge: TextStyle(
          color: _deepBlack,
          fontSize: 32,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        headlineMedium: TextStyle(
          color: _deepBlack,
          fontSize: 28,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        headlineSmall: TextStyle(
          color: _deepBlack,
          fontSize: 24,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        titleLarge: TextStyle(
          color: _deepBlack,
          fontSize: 22,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
        titleMedium: TextStyle(
          color: _deepBlack,
          fontSize: 16,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.15,
        ),
        titleSmall: TextStyle(
          color: _goldAccent,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
        bodyLarge: TextStyle(
          color: _deepBlack,
          fontSize: 16,
          fontWeight: FontWeight.normal,
          letterSpacing: 0.5,
        ),
        bodyMedium: TextStyle(
          color: _deepBlack,
          fontSize: 14,
          fontWeight: FontWeight.normal,
          letterSpacing: 0.25,
        ),
        bodySmall: TextStyle(
          color: _deepBlack,
          fontSize: 12,
          fontWeight: FontWeight.normal,
          letterSpacing: 0.4,
        ),
        labelLarge: TextStyle(
          color: _goldAccent,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
        labelMedium: TextStyle(
          color: _goldAccent,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.5,
        ),
        labelSmall: TextStyle(
          color: _goldAccent,
          fontSize: 11,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
