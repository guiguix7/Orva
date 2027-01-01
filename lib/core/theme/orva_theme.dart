import 'package:flutter/material.dart';

/// User-selectable accent palette. Each palette ships explicit light/dark
/// tones so contrast with white text and dark surfaces stays readable.
final class OrvaAccentPalette {
  const OrvaAccentPalette({
    required this.id,
    required this.label,
    required this.primary,
    required this.primary900,
    required this.primary500,
    required this.primary300,
    required this.primary100,
    required this.primary50,
    required this.darkPrimary,
  });

  final String id;
  final String label;
  final Color primary;
  final Color primary900;
  final Color primary500;
  final Color primary300;
  final Color primary100;
  final Color primary50;
  final Color darkPrimary;

  static const String defaultId = 'esmeralda';

  static const List<OrvaAccentPalette> values = [
    OrvaAccentPalette(
      id: 'esmeralda',
      label: 'Esmeralda',
      primary: Color(0xFF2F5D57),
      primary900: Color(0xFF16312E),
      primary500: Color(0xFF4A857E),
      primary300: Color(0xFF8FB8B2),
      primary100: Color(0xFFDCEAE7),
      primary50: Color(0xFFEFF6F4),
      darkPrimary: Color(0xFF7FB8B1),
    ),
    OrvaAccentPalette(
      id: 'terracota',
      label: 'Terracota',
      primary: Color(0xFF9A4F32),
      primary900: Color(0xFF3A1E13),
      primary500: Color(0xFFC97B5A),
      primary300: Color(0xFFE4B29B),
      primary100: Color(0xFFF7E4DA),
      primary50: Color(0xFFFBF3EF),
      darkPrimary: Color(0xFFE7AE96),
    ),
    OrvaAccentPalette(
      id: 'ouro',
      label: 'Ouro',
      primary: Color(0xFF8A681C),
      primary900: Color(0xFF2E2208),
      primary500: Color(0xFFC2932F),
      primary300: Color(0xFFE5C681),
      primary100: Color(0xFFF7EAC9),
      primary50: Color(0xFFFCF8ED),
      darkPrimary: Color(0xFFE8C06A),
    ),
    OrvaAccentPalette(
      id: 'oceano',
      label: 'Oceano',
      primary: Color(0xFF2F6082),
      primary900: Color(0xFF132838),
      primary500: Color(0xFF4F82A6),
      primary300: Color(0xFF9FBED5),
      primary100: Color(0xFFDBE8F2),
      primary50: Color(0xFFEEF5FA),
      darkPrimary: Color(0xFF93C0DF),
    ),
    OrvaAccentPalette(
      id: 'ameixa',
      label: 'Ameixa',
      primary: Color(0xFF6B4A7C),
      primary900: Color(0xFF2B1D33),
      primary500: Color(0xFF8E6DA0),
      primary300: Color(0xFFBDA7CB),
      primary100: Color(0xFFEBE2F1),
      primary50: Color(0xFFF6F1F9),
      darkPrimary: Color(0xFFC6AAD4),
    ),
    // Unlockable palettes (Chama/XP). Existing five above stay free.
    OrvaAccentPalette(
      id: 'aurora',
      label: 'Aurora',
      primary: Color(0xFF6A4C93),
      primary900: Color(0xFF261A36),
      primary500: Color(0xFF8B6BB5),
      primary300: Color(0xFFC5B1DC),
      primary100: Color(0xFFE9E1F3),
      primary50: Color(0xFFF4EFF9),
      darkPrimary: Color(0xFFC9AEE8),
    ),
    OrvaAccentPalette(
      id: 'floresta',
      label: 'Floresta',
      primary: Color(0xFF3F6B45),
      primary900: Color(0xFF182A1B),
      primary500: Color(0xFF5F8E66),
      primary300: Color(0xFFA6CBA9),
      primary100: Color(0xFFDDECDF),
      primary50: Color(0xFFEFF7F0),
      darkPrimary: Color(0xFF93C79A),
    ),
    OrvaAccentPalette(
      id: 'grafite',
      label: 'Grafite',
      primary: Color(0xFF4A4A52),
      primary900: Color(0xFF1D1D22),
      primary500: Color(0xFF6E6E78),
      primary300: Color(0xFFB4B4BD),
      primary100: Color(0xFFE4E4E9),
      primary50: Color(0xFFF2F2F5),
      darkPrimary: Color(0xFFC4C4CD),
    ),
    OrvaAccentPalette(
      id: 'pessego',
      label: 'Pêssego',
      primary: Color(0xFFA14D5A),
      primary900: Color(0xFF3A1820),
      primary500: Color(0xFFC77885),
      primary300: Color(0xFFE5B2BB),
      primary100: Color(0xFFF7E1E5),
      primary50: Color(0xFFFBF1F3),
      darkPrimary: Color(0xFFEBA7B2),
    ),
  ];

  static OrvaAccentPalette byId(String? id) {
    final key = id?.trim().toLowerCase();
    for (final palette in values) {
      if (palette.id == key) return palette;
    }
    return values.first;
  }
}

abstract final class OrvaColors {
  static const canvas = Color(0xFFFAF7F2);
  static const surface = Color(0xFFFFFFFF);
  static const subtle = Color(0xFFF2EDE5);
  static const border = Color(0xFFE8E2D8);
  static const borderStrong = Color(0xFFD6CFC1);
  static const text = Color(0xFF2B2A28);
  static const secondaryText = Color(0xFF6B6862);
  static const tertiaryText = Color(0xFF9C9790);
  static const terracotta = Color(0xFFC97B5A);
  static const terracottaLight = Color(0xFFF6E3D8);
  static const mustard = Color(0xFFE0A93B);
  static const accent100 = Color(0xFFFBF0D2);
  static const success = Color(0xFF4A9E6E);
  static const error = Color(0xFFC25A4E);
  static const information = Color(0xFF4A7A9E);

  static const darkCanvas = Color(0xFF1A1815);
  static const darkSurface = Color(0xFF242220);
  static const darkSubtle = Color(0xFF2E2B28);
  static const darkBorder = Color(0xFF3A3633);
  static const darkText = Color(0xFFF0EBE3);
  static const darkSecondary = Color(0xFFA8A29A);

  static OrvaAccentPalette _accent = OrvaAccentPalette.values.first;

  /// Active palette, selected in Settings → Aparência and persisted locally.
  static OrvaAccentPalette get accent => _accent;

  /// Applies the accent palette before the next theme build.
  static void applyAccent(String? id) {
    _accent = OrvaAccentPalette.byId(id);
  }

  /// Resets to the default palette. Used by tests to keep isolation.
  static void resetAccent() {
    _accent = OrvaAccentPalette.values.first;
  }

  static Color get primary => _accent.primary;
  static Color get primary900 => _accent.primary900;
  static Color get primary500 => _accent.primary500;
  static Color get primary300 => _accent.primary300;
  static Color get primary100 => _accent.primary100;
  static Color get primary50 => _accent.primary50;
  static Color get darkPrimary => _accent.darkPrimary;
}

/// Estilo para números/horários/contadores (ver seção 9 do prompt mestre).
/// Usa JetBrains Mono quando os arquivos de fonte estiverem presentes (ver
/// assets/fonts/README.md); cai graciosamente em uma fonte monoespaçada do
/// sistema enquanto isso não acontece.
TextStyle orvaMonoStyle({
  double fontSize = 16,
  FontWeight fontWeight = FontWeight.w600,
  Color? color,
  double? letterSpacing,
}) {
  return TextStyle(
    fontFamily: 'JetBrainsMono',
    fontFamilyFallback: const ['Roboto Mono', 'Courier', 'monospace'],
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: letterSpacing,
  );
}

ThemeData buildOrvaLightTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: OrvaColors.primary,
    brightness: Brightness.light,
    surface: OrvaColors.surface,
    primary: OrvaColors.primary,
    error: OrvaColors.error,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Inter',
    fontFamilyFallback: const ['Roboto', 'sans-serif'],
    scaffoldBackgroundColor: OrvaColors.canvas,
    dividerColor: OrvaColors.border,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: OrvaColors.canvas,
      foregroundColor: OrvaColors.text,
      elevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: OrvaColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: OrvaColors.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: OrvaColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: OrvaColors.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: OrvaColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: OrvaColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: OrvaColors.error),
      ),
      labelStyle: const TextStyle(color: OrvaColors.secondaryText),
      hintStyle: const TextStyle(color: OrvaColors.tertiaryText),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: OrvaColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: OrvaColors.primary,
        minimumSize: const Size(44, 44),
        side: const BorderSide(color: OrvaColors.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textTheme: const TextTheme(
      displaySmall: TextStyle(
        fontSize: 36,
        height: 1.12,
        fontWeight: FontWeight.w600,
        color: OrvaColors.text,
        letterSpacing: -1.2,
        fontFamily: 'Fraunces',
        fontFamilyFallback: ['Georgia', 'serif'],
      ),
      headlineMedium: TextStyle(
        fontSize: 28,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: OrvaColors.text,
        letterSpacing: -0.6,
        fontFamily: 'Fraunces',
        fontFamilyFallback: ['Georgia', 'serif'],
      ),
      titleLarge: TextStyle(
        fontSize: 22,
        height: 1.28,
        fontWeight: FontWeight.w600,
        color: OrvaColors.text,
        letterSpacing: -0.2,
      ),
      titleMedium: TextStyle(
        fontSize: 18,
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: OrvaColors.text,
      ),
      bodyLarge: TextStyle(fontSize: 16, height: 1.5, color: OrvaColors.text),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: OrvaColors.secondaryText,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        height: 1.4,
        color: OrvaColors.secondaryText,
      ),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: OrvaColors.surface,
      indicatorColor: OrvaColors.primary100,
      elevation: 0,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: OrvaColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: const TextStyle(
        fontSize: 19,
        height: 1.3,
        fontWeight: FontWeight.w700,
        color: OrvaColors.text,
        fontFamily: 'Inter',
        fontFamilyFallback: ['Roboto', 'sans-serif'],
      ),
      contentTextStyle: const TextStyle(
        fontSize: 14,
        height: 1.5,
        color: OrvaColors.secondaryText,
        fontFamily: 'Inter',
        fontFamilyFallback: ['Roboto', 'sans-serif'],
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: OrvaColors.surface,
      modalBackgroundColor: OrvaColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    visualDensity: VisualDensity.standard,
  );
}

ThemeData buildOrvaDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: OrvaColors.darkPrimary,
    brightness: Brightness.dark,
    surface: OrvaColors.darkSurface,
    primary: OrvaColors.darkPrimary,
    error: const Color(0xFFE28B81),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Inter',
    fontFamilyFallback: const ['Roboto', 'sans-serif'],
    scaffoldBackgroundColor: OrvaColors.darkCanvas,
    dividerColor: OrvaColors.darkBorder,
    appBarTheme: const AppBarTheme(
      backgroundColor: OrvaColors.darkCanvas,
      foregroundColor: OrvaColors.darkText,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: OrvaColors.darkSurface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: OrvaColors.darkBorder),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: OrvaColors.darkSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: OrvaColors.darkBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: OrvaColors.darkBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: OrvaColors.darkPrimary, width: 1.5),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: OrvaColors.darkPrimary,
        foregroundColor: OrvaColors.primary900,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textTheme: const TextTheme(
      displaySmall: TextStyle(
        fontSize: 36,
        height: 1.12,
        fontWeight: FontWeight.w600,
        color: OrvaColors.darkText,
        letterSpacing: -1.2,
        fontFamily: 'Fraunces',
        fontFamilyFallback: ['Georgia', 'serif'],
      ),
      headlineMedium: TextStyle(
        fontSize: 28,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: OrvaColors.darkText,
        letterSpacing: -0.6,
        fontFamily: 'Fraunces',
        fontFamilyFallback: ['Georgia', 'serif'],
      ),
      titleLarge: TextStyle(
        fontSize: 22,
        height: 1.28,
        fontWeight: FontWeight.w600,
        color: OrvaColors.darkText,
      ),
      titleMedium: TextStyle(
        fontSize: 18,
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: OrvaColors.darkText,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        height: 1.5,
        color: OrvaColors.darkText,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: OrvaColors.darkSecondary,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        height: 1.4,
        color: OrvaColors.darkSecondary,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: OrvaColors.darkSurface,
      indicatorColor: OrvaColors.accent.primary500.withValues(alpha: 0.38),
      elevation: 0,
      height: 72,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: OrvaColors.darkSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: const TextStyle(
        fontSize: 19,
        height: 1.3,
        fontWeight: FontWeight.w700,
        color: OrvaColors.darkText,
        fontFamily: 'Inter',
        fontFamilyFallback: ['Roboto', 'sans-serif'],
      ),
      contentTextStyle: const TextStyle(
        fontSize: 14,
        height: 1.5,
        color: OrvaColors.darkSecondary,
        fontFamily: 'Inter',
        fontFamilyFallback: ['Roboto', 'sans-serif'],
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: OrvaColors.darkSurface,
      modalBackgroundColor: OrvaColors.darkSurface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
  );
}
