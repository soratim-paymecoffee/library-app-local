import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ---------------------------------------------------------------------------
/// COLOR TOKENS — single source of truth.
/// Widgets must reference these; no inline hex values anywhere else.
/// ---------------------------------------------------------------------------
class AppColors {
  // -- Brand --
  static const navy = Color(0xFF0F2545);
  static const navyLight = Color(0xFF1C3A63);

  /// Navy @ 35% — outlined-button/input borders. Precomputed so it stays `const`.
  static const navy35 = Color(0x590F2545);

  // -- Status: Available --
  /// Passes WCAG AA (≥4.5:1) on white — safe for text AND icons.
  static const green = Color(0xFF187A50);
  static const greenLight = Color(0xFFE3F5EC);

  // -- Status: Borrowed / due soon --
  /// Decorative only (icons, accents) — NOT readable as text on white.
  static const amber = Color(0xFFF5A623);
  static const amberLight = Color(0xFFFFF8E1);

  /// Amber-family text for labels sitting on [amberLight].
  static const amberDark = Color(0xFF9A5B13);

  // -- Status: Overdue --
  /// Decorative only — pair text usage with [red] only at ≥14px bold, or darken.
  static const red = Color(0xFFE94B4B);
  static const redLight = Color(0xFFFDECEC);

  // -- Status: Reserved / on hold / in transit --
  static const info = Color(0xFF2563AE); // ~5.4:1 on white — AA ok
  static const infoLight = Color(0xFFE7F0FA);

  // -- Surfaces --
  static const background = Color(0xFFF6F5FA);
  static const surface = Colors.white;
  static const cardBorder = Color(0xFFE7E6F0);

  /// Black @ 5% — detail-row dividers inside cards.
  static const hairline = Color(0x0D000000);

  // -- Text --
  static const textPrimary = Color(0xFF1A1A2E);
  static const textSecondary = Color(0xFF6B6B85); // AA on white
  /// Hints/placeholders only — never for meaningful text.
  static const textTertiary = Color(0xFF9C9CB4);

  static const accent = Color(
    0xFF6D4FA3,
  ); // Members tile — muted purple, harmonizes with navy
  static const accentLight = Color(0xFFEFEAF9);

  AppColors._();
}

/// ---------------------------------------------------------------------------
/// RADIUS SCALE — the four steps everything snaps to.
/// ---------------------------------------------------------------------------
class AppRadius {
  static const double sm = 12; // inputs, snackbars, list tiles
  static const double md = 14; // buttons
  static const double lg = 16; // cards
  static const double xl = 20; // dialogs, sheets, pill shapes
  AppRadius._();
}

/// ---------------------------------------------------------------------------
/// TYPOGRAPHY — Manrope, pinned explicitly so font never depends on
/// ambient DefaultTextStyle inheritance.
/// Interactive-element styles (button, labelSm) intentionally omit color —
/// the widget's foregroundColor should win.
/// ---------------------------------------------------------------------------
class AppText {
  static TextStyle _s(double size, FontWeight w, [Color? color]) =>
      GoogleFonts.manrope(fontSize: size, fontWeight: w, color: color);

  static final titleLg = _s(20, FontWeight.w700, AppColors.textPrimary);
  static final titleMd = _s(16, FontWeight.w600, AppColors.textPrimary);
  static final titleSm = _s(14, FontWeight.w600, AppColors.textPrimary);
  static final bodyLg = _s(15, FontWeight.w400, AppColors.textPrimary);
  static final body = _s(14, FontWeight.w400, AppColors.textPrimary);
  static final bodySm = _s(13, FontWeight.w400, AppColors.textSecondary);

  static final labelSm = _s(12, FontWeight.w600);
  static final pill = labelSm.copyWith(color: AppColors.green); // status chips
  static final button = _s(15, FontWeight.w600);

  AppText._();
}

class AppTheme {
  static ThemeData light() {
    return ThemeData(
      useMaterial3: true, // pinned — M3 defaults won't shift under us
      scaffoldBackgroundColor: AppColors.background,
      primaryColor: AppColors.navy,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.navy,
        primary: AppColors.navy,
        secondary: AppColors.green,
        surface: AppColors.surface,
        error: AppColors.red,
        outlineVariant: AppColors.cardBorder,
      ),

      // -- Text --
      textTheme: GoogleFonts.manropeTextTheme().copyWith(
        titleLarge: AppText.titleLg,
        titleMedium: AppText.titleMd,
        titleSmall: AppText.titleSm,
        bodyLarge: AppText.bodyLg,
        bodyMedium: AppText.body,
        bodySmall: AppText.bodySm,
        labelLarge: AppText.labelSm.copyWith(color: AppColors.textPrimary),
      ),

      // -- App bar --
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0, // kills the M3 scroll tint
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: AppText.titleLg,
      ),

      // -- Cards --
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),

      // -- Buttons --
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: AppText.button,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.navy,
          side: const BorderSide(color: AppColors.navy35),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: AppText.button,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.navy,
          textStyle: AppText.button.copyWith(fontSize: 14),
        ),
      ),

      // -- Inputs --
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: _inputBorder(),
        enabledBorder: _inputBorder(),
        focusedBorder: _inputBorder(color: AppColors.navy, width: 1.5),
        errorBorder: _inputBorder(color: AppColors.red),
        focusedErrorBorder: _inputBorder(color: AppColors.red, width: 1.5),
        errorStyle: AppText.labelSm.copyWith(color: AppColors.red),
        labelStyle: AppText.body.copyWith(color: AppColors.textSecondary),
        hintStyle: AppText.body.copyWith(color: AppColors.textTertiary),
      ),

      // -- Chips: default renders as the "Available" pill.
      // Override backgroundColor/labelStyle per status in widgets
      // (amberDark on amberLight, red on redLight, info on infoLight).
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.greenLight,
        labelStyle: AppText.pill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl), // pill
        ),
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      ),

      // -- Selection controls (previously fell back to seed purple) --
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? Colors.white
              : AppColors.textTertiary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.navy
              : AppColors.cardBorder,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.navy
              : Colors.transparent,
        ),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        side: const BorderSide(color: AppColors.textTertiary, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.navy
              : AppColors.textTertiary,
        ),
      ),

      // -- Navigation --
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.navy.withValues(alpha: 0.08),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? AppColors.navy
                : AppColors.textSecondary,
          ),
        ),
        labelTextStyle: WidgetStatePropertyAll(
          AppText.labelSm.copyWith(color: AppColors.navy),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.navy,
        unselectedLabelColor: AppColors.textSecondary,
        labelStyle: AppText.titleSm,
        unselectedLabelStyle: AppText.body,
        indicatorColor: AppColors.navy,
        dividerColor: AppColors.hairline,
      ),

      // -- Containers --
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        titleTextStyle: AppText.titleMd,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl),
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.textSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),

      // -- Feedback --
      dividerTheme: const DividerThemeData(
        thickness: 1,
        space: 1,
        color: AppColors.hairline,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.navy,
        contentTextStyle: AppText.body.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.navy,
      ),
    );
  }

  static OutlineInputBorder _inputBorder({Color? color, double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      borderSide: BorderSide(
        color: color ?? AppColors.cardBorder,
        width: width,
      ),
    );
  }
}
