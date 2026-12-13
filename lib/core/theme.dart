import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ==========================================
// NEW COLORS (Used in the modern Home Screen)
// ==========================================
class AppColors {
  static const primary = Color(0xFF7B61FF);
  static const accent = Color(0xFFFF6B6B);
  static const bgLight = Color(0xFFF8F9FB);
  static const bgDark = Color(0xFF12121A);
  static const textPrimary = Color(0xFF1E1E2D);
  static const textSecondary = Color(0xFF8A8A9E);
  static const orange = Color(0xFFFF9F43);
  static const blue = Color(0xFF4A90E2);
  static const green = Color(0xFF2ED573);
}

// ==========================================
// LEGACY COLORS (Used in Camera, Widgets, & existing Screens)
// This fixes the "Brand isn't defined" errors
// ==========================================
class Brand {
  static const violet = Color(0xFF7B61FF);
  static const coral = Color(0xFFFF6B6B);
  static const ink = Color(0xFF1E1E2D);

  static const good = Color(0xFF2ED573);
  static const close = Color(0xFFFF9F43);
  static const off = Color(0xFF8A8A9E);

  static const gradient = LinearGradient(
    colors: [violet, coral],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

// ==========================================
// GLOBAL THEME BUILDER
// ==========================================
ThemeData buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
      primary: AppColors.primary,
      secondary: AppColors.accent,
      surface: isDark ? const Color(0xFF1E1E2A) : Colors.white,
    ),
    scaffoldBackgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
  );

  final textColor = isDark ? Colors.white : AppColors.textPrimary;
  final subTextColor = isDark ? Colors.grey.shade400 : AppColors.textSecondary;

  return base.copyWith(
    // ---------- TYPOGRAPHY ----------
    textTheme: GoogleFonts.outfitTextTheme(base.textTheme).apply(
      bodyColor: textColor,
      displayColor: textColor,
    ),

    // ---------- APP BAR ----------
    appBarTheme: AppBarTheme(
      backgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: textColor),
      titleTextStyle: GoogleFonts.outfit(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: textColor,
      ),
    ),

    // ---------- CARDS ----------
    cardTheme: CardThemeData(
      color: isDark ? const Color(0xFF1E1E2A) : Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04),
        ),
      ),
    ),

    // ---------- BOTTOM NAVIGATION ----------
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: isDark ? const Color(0xFF1E1E2A) : Colors.white,
      elevation: 0,
      indicatorColor: AppColors.primary.withOpacity(0.15),
      labelTextStyle: WidgetStatePropertyAll(
        GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w500),
      ),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: AppColors.primary);
        }
        return IconThemeData(color: subTextColor);
      }),
    ),

    // ---------- BUTTONS ----------
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        textStyle: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        textStyle: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: BorderSide(color: AppColors.primary.withOpacity(0.4)),
        textStyle: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),

    // ---------- INPUT FIELDS ----------
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark ? const Color(0xFF2A2A3A) : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      hintStyle: GoogleFonts.outfit(color: subTextColor, fontSize: 14),
    ),

    // ---------- SWITCHES ----------
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return AppColors.primary;
        return isDark ? Colors.grey.shade700 : Colors.grey.shade300;
      }),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),

    // ---------- SNACKBAR ----------
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark ? Colors.white : AppColors.textPrimary,
      contentTextStyle: GoogleFonts.outfit(
        color: isDark ? Colors.black : Colors.white,
        fontSize: 13,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),

    // ---------- DIVIDERS ----------
    dividerTheme: DividerThemeData(
      color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.05),
      thickness: 1,
      space: 1,
    ),
  );
}