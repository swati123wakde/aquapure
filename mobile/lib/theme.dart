import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Brand colours: deep charcoal surfaces with an amber accent.
class AppColors {
  static const amber = Color(0xFFFFB300);
  static const amberDeep = Color(0xFFFF8F00);
  static const amberLightModeText = Color(0xFFB45309);
  static const dealer = Color(0xFFFF7043); // deep orange for wholesale UI
  static const success = Color(0xFF22C55E);
  static const danger = Color(0xFFEF4444);
  static const info = Color(0xFF38BDF8);
  static const warning = Color(0xFFF59E0B);
  static const purple = Color(0xFFA78BFA);

  // Dark
  static const darkBg = Color(0xFF0E0E11);
  static const darkSurface = Color(0xFF17171C);
  static const darkCard = Color(0xFF1F1F26);
  static const darkBorder = Color(0xFF2C2C35);
  // Light
  static const lightBg = Color(0xFFFAF8F3);
  static const lightCard = Colors.white;
  static const lightBorder = Color(0xFFECE6D8);
}

class AppTheme {
  static ThemeData dark() => _build(Brightness.dark);
  static ThemeData light() => _build(Brightness.light);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.amber, brightness: b).copyWith(
      primary: dark ? AppColors.amber : AppColors.amberDeep,
      onPrimary: Colors.black,
      secondary: AppColors.amberDeep,
      surface: dark ? AppColors.darkSurface : AppColors.lightCard,
      onSurface: dark ? const Color(0xFFF1F1F4) : const Color(0xFF1C1917),
      surfaceContainerHighest: dark ? AppColors.darkCard : const Color(0xFFF5F0E6),
      outline: dark ? AppColors.darkBorder : AppColors.lightBorder,
      error: AppColors.danger,
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: scheme.outline),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? AppColors.darkBg : AppColors.lightBg,
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? AppColors.darkBg : AppColors.lightBg,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(color: scheme.onSurface, fontSize: 20, fontWeight: FontWeight.w800),
      ),
      cardTheme: CardThemeData(
        color: dark ? AppColors.darkCard : AppColors.lightCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outline.withValues(alpha: dark ? 1 : 0.8)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? AppColors.darkCard : Colors.white,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: BorderSide(color: scheme.primary, width: 1.6)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: Colors.black,
          minimumSize: const Size.fromHeight(52),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size.fromHeight(50),
          side: BorderSide(color: scheme.outline),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide(color: scheme.outline),
        selectedColor: scheme.primary,
        checkmarkColor: Colors.black,
        labelStyle: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? AppColors.darkSurface : Colors.white,
        indicatorColor: scheme.primary.withValues(alpha: 0.22),
        labelTextStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurface)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? const Color(0xFF2A2A33) : const Color(0xFF1C1917),
        contentTextStyle: const TextStyle(color: Colors.white),
        actionTextColor: AppColors.amber,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(color: scheme.outline, space: 1),
    );
  }
}

/// Dark / Light / System — persisted. Dark is the default look of the app.
class ThemeController extends ChangeNotifier {
  static const _key = 'theme_mode';
  ThemeMode _mode = ThemeMode.dark;
  ThemeMode get mode => _mode;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _mode = ThemeMode.values.firstWhere((m) => m.name == prefs.getString(_key), orElse: () => ThemeMode.dark);
    notifyListeners();
  }

  Future<void> setMode(ThemeMode m) async {
    _mode = m;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, m.name);
  }
}

extension ThemeX on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get muted => isDark ? const Color(0xFF9A9AA8) : const Color(0xFF78716C);
  Color get cardColor => isDark ? AppColors.darkCard : AppColors.lightCard;
  Color get accentText => isDark ? AppColors.amber : AppColors.amberLightModeText;
}
