
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class KsnColors {
  static const primary = Color(0xFF1B4D3E);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFFBAEED9);
  static const onPrimaryContainer = Color(0xFF002117);
  static const secondary = Color(0xFF6A5D40);
  static const secondaryContainer = Color(0xFFF1DEB8);
  static const onSecondaryContainer = Color(0xFF3A2F16);
  static const warmSand = Color(0xFFD9C7A3);
  static const onWarmSand = Color(0xFF231A04);
  static const tertiary = Color(0xFF4C221C);
  static const surface = Color(0xFFFFFFFF);
  static const onSurface = Color(0xFF191C1B);
  static const onSurfaceVariant = Color(0xFF404945);
  static const surfaceLow = Color(0xFFF6F7F4);
  static const surfaceContainer = Color(0xFFEDEEEB);
  static const surfaceHigh = Color(0xFFE2E3E0);
  static const outline = Color(0xFF707974);
  static const outlineVariant = Color(0xFFC0C9C3);
  static const error = Color(0xFFBA1A1A);
  static const errorContainer = Color(0xFFFFDAD6);
  static const onErrorContainer = Color(0xFF93000A);
}

class KsnSpace {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 20.0, x2 = 24.0, x3 = 32.0, x4 = 48.0;
  static const pageH = 20.0;
}

class KsnRadius {
  static const sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, full = 9999.0;
}

/// Motion tokens.
class KsnMotion {
  static const state = Duration(milliseconds: 120);
  static const surface = Duration(milliseconds: 250);
  static const surfaceCurve = Cubic(0.2, 0, 0, 1);
}

class KsnText {
  static TextStyle _s(double size, FontWeight w, double h, [double ls = 0]) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: w,
        height: h / size,
        letterSpacing: ls,
        color: KsnColors.onSurface,
      );

  // Resolved once: these were getters, so every KsnText access re-ran the
  // Google Fonts lookup and allocated a fresh TextStyle during build.
  static final TextStyle displayLg = _s(36, FontWeight.w700, 44, -0.5);
  static final TextStyle displayMobile = _s(28, FontWeight.w700, 34, -0.4);
  static final TextStyle headlineLg = _s(32, FontWeight.w700, 40, -0.4);
  static final TextStyle headlineMd = _s(24, FontWeight.w700, 30, -0.3);
  static final TextStyle headlineSm = _s(20, FontWeight.w600, 26, -0.2);
  static final TextStyle titleMd = _s(16, FontWeight.w600, 22);
  static final TextStyle bodyLg = _s(16, FontWeight.w400, 24);
  static final TextStyle bodyMd = _s(14, FontWeight.w400, 20);
  static final TextStyle labelLg = _s(15, FontWeight.w600, 20);
  static final TextStyle labelMd = _s(13, FontWeight.w500, 18, 0.1);
  static final TextStyle labelSm = _s(12, FontWeight.w500, 16, 0.2);
}

extension KsnTextStyleX on TextStyle {
  /// Tabular numerals for prices, areas and coordinates.
  TextStyle get tabular => copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  TextStyle colored(Color c) => copyWith(color: c);
  TextStyle get variant => copyWith(color: KsnColors.onSurfaceVariant);
  TextStyle get onPrimary => copyWith(color: KsnColors.onPrimary);
  TextStyle weight(FontWeight w) => copyWith(fontWeight: w);
}

ThemeData buildKsnTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: KsnColors.primary,
    onPrimary: KsnColors.onPrimary,
    primaryContainer: KsnColors.primaryContainer,
    onPrimaryContainer: KsnColors.onPrimaryContainer,
    secondary: KsnColors.secondary,
    onSecondary: Colors.white,
    secondaryContainer: KsnColors.secondaryContainer,
    onSecondaryContainer: KsnColors.onSecondaryContainer,
    tertiary: KsnColors.tertiary,
    onTertiary: Colors.white,
    error: KsnColors.error,
    onError: Colors.white,
    errorContainer: KsnColors.errorContainer,
    onErrorContainer: KsnColors.onErrorContainer,
    surface: KsnColors.surface,
    onSurface: KsnColors.onSurface,
    onSurfaceVariant: KsnColors.onSurfaceVariant,
    outline: KsnColors.outline,
    outlineVariant: KsnColors.outlineVariant,
    surfaceContainerLow: KsnColors.surfaceLow,
    surfaceContainer: KsnColors.surfaceContainer,
    surfaceContainerHigh: KsnColors.surfaceHigh,
  );

  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(KsnRadius.md),
        borderSide: BorderSide(color: c, width: w),
      );

  final textTheme = TextTheme(
    displayLarge: KsnText.displayLg,
    displayMedium: KsnText.displayMobile,
    headlineLarge: KsnText.headlineLg,
    headlineMedium: KsnText.headlineMd,
    headlineSmall: KsnText.headlineSm,
    titleMedium: KsnText.titleMd,
    bodyLarge: KsnText.bodyLg,
    bodyMedium: KsnText.bodyMd,
    labelLarge: KsnText.labelLg,
    labelMedium: KsnText.labelMd,
    labelSmall: KsnText.labelSm,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: KsnColors.surface,
    textTheme: textTheme,
    splashFactory: NoSplash.splashFactory,
    dividerColor: KsnColors.outlineVariant,
    // Component defaults so callers cannot drift off the contract: sheets use
    // the 24 top radius and white surface instead of Material's 28, toasts use
    // the onSurface ground, and bare TextButtons sit on the label grid.
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: KsnColors.surface,
      modalBackgroundColor: KsnColors.surface,
      modalBarrierColor: Colors.black54,
      elevation: 0,
      modalElevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(KsnRadius.xl)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: KsnColors.onSurface,
      contentTextStyle: KsnText.labelMd.colored(Colors.white),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KsnRadius.md),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: KsnColors.primary,
        textStyle: KsnText.labelMd,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 40),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KsnColors.surfaceContainer,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: KsnText.bodyMd.colored(KsnColors.outline),
      border: border(Colors.transparent),
      enabledBorder: border(Colors.transparent),
      focusedBorder: border(KsnColors.primary, 2),
      errorBorder: border(KsnColors.error),
    ),
  );
}
