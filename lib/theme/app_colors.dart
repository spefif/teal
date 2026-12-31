import 'dart:ui' show FontFeature;
import 'package:material_ui/material_ui.dart';

/// Design System v3.0 — Editorial Plum (#381932) & Milk (#FFF3E6) palette
/// for Teal by spefifjid. Every foreground/background pair is tuned for
/// crisp shopfloor readability and WCAG AA/AAA contrast.
class AppColors {
  const AppColors._();

  // ---- Core Brand Duo ----
  static const Color plum = Color(0xFF381932);
  static const Color plumDeep = Color(0xFF240F20);
  static const Color plumElevated = Color(0xFF472240);
  static const Color plumMid = Color(0xFF5E3456);
  static const Color plumSoft = Color(0xFFF2E5EE);
  static const Color plumBorder = Color(0xFFDECBD8);
  static const Color plumShadow = Color(0x12381932);
  static const Color plumRimOnDark = Color(0x28FFF3E6);

  static const Color milk = Color(0xFFFFF3E6);
  static const Color milkPure = Color(0xFFFFFAF3);
  static const Color milkWarm = Color(0xFFF7E8D8);
  static const Color milkBackdrop = Color(0xFFF0E2D3);
  static const Color milkMutedText = Color(0xFFE8D5E3);
  static const Color warmGold = Color(0xFFF0D9B5);

  // ---- Warm Neutrals & Borders ----
  static const Color border = Color(0xFFE8D7C5);
  static const Color borderStrong = Color(0xFFD6C0AA);
  static const Color dividerOnDark = Color(0x24FFF3E6);

  static const Color textPrimary = Color(0xFF240F20);
  static const Color textSecondary = Color(0xFF594153);
  static const Color textMuted = Color(0xFF735A6D);
  static const Color textHint = Color(0xFF9B8395);

  // ---- Refined Accent & Semantic Tokens ----
  static const Color terracotta = Color(0xFF9E472A);
  static const Color terracottaSoft = Color(0xFFF7E6DF);
  static const Color terracottaBorder = Color(0xFFE2BFAF);

  static const Color success = Color(0xFF1F5B42);
  static const Color successSoft = Color(0xFFE3EFE8);
  static const Color successBorder = Color(0xFFC2DBCC);

  static const Color warning = Color(0xFF8C4F0B);
  static const Color warningSoft = Color(0xFFFBEAD2);
  static const Color warningBorder = Color(0xFFE8CCA0);

  static const Color danger = Color(0xFF9E2436);
  static const Color dangerSoft = Color(0xFFF9E2E5);
  static const Color dangerBorder = Color(0xFFE6B5BC);
}

class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;
}

class AppRadii {
  const AppRadii._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double pill = 999;
}

/// Helper styles ensuring tabular numerals for currencies, receipts & stock counts.
class AppText {
  const AppText._();

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static TextStyle display(double size, {Color color = AppColors.plum}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: color,
        letterSpacing: -0.45,
        height: 1.15,
      );

  static TextStyle money(
    double size, {
    Color color = AppColors.plumDeep,
    FontWeight weight = FontWeight.w800,
  }) =>
      TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: -0.3,
        fontFeatures: tabular,
      );

  static TextStyle microLabel({Color color = AppColors.textMuted}) => TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: 0.75,
      );
}

ThemeData buildTealTheme() {
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.milk,
    colorScheme: const ColorScheme.light(
      primary: AppColors.plum,
      onPrimary: AppColors.milk,
      secondary: AppColors.plumMid,
      onSecondary: AppColors.milk,
      tertiary: AppColors.terracotta,
      error: AppColors.danger,
      onError: AppColors.milkPure,
      surface: AppColors.milkPure,
      onSurface: AppColors.plumDeep,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.milk,
      foregroundColor: AppColors.plum,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColors.plum,
        fontSize: 19,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.35,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.milkPure,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      hintStyle: const TextStyle(color: AppColors.textHint, fontSize: 13),
      labelStyle: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: const BorderSide(color: AppColors.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: const BorderSide(color: AppColors.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: const BorderSide(color: AppColors.plum, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.plum,
        foregroundColor: AppColors.milk,
        elevation: 0,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        textStyle: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.15,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.plum,
        backgroundColor: AppColors.milkPure,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: AppColors.borderStrong, width: 1.25),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        textStyle: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.milkPure,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        side: const BorderSide(color: AppColors.border),
      ),
      titleTextStyle: const TextStyle(
        color: AppColors.plum,
        fontSize: 17,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.25,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.milkPure,
      selectedColor: AppColors.plum,
      side: const BorderSide(color: AppColors.borderStrong),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      labelStyle: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: AppColors.plumDeep,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.plum,
      contentTextStyle: const TextStyle(
        color: AppColors.milk,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
    ),
  );
}
