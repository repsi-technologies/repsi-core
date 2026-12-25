import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// Gabarito for headings and large numbers, Figtree for everything else. Both are bundled (pubspec.yaml).
class AppTypography {
  static const String fontFamily = 'Figtree';
  static const String headingFamily = 'Gabarito';

  /// Supplies the rupee sign, which neither family has.
  static const List<String> symbols = ['RepsiSymbols'];

  /// Figtree has no Tamil, Malayalam or Devanagari glyphs. For those languages the matching
  /// Noto Sans family is loaded (only for the active language) and used as the fallback; the
  /// platform's own Indic fonts still cover anything else.
  static List<String> scriptFallback(String languageCode) {
    final TextStyle? style = switch (languageCode) {
      'ta' => GoogleFonts.notoSansTamil(),
      'ml' => GoogleFonts.notoSansMalayalam(),
      'hi' => GoogleFonts.notoSansDevanagari(),
      _ => null,
    };
    final family = style?.fontFamily;
    return family == null ? const [] : [...symbols, family];
  }

  static ThemeData withScriptFallback(ThemeData theme, List<String> fallback) {
    if (fallback.isEmpty) return theme;
    return theme.copyWith(
      textTheme: _textThemeForScript(theme.textTheme).apply(fontFamilyFallback: fallback),
      primaryTextTheme: _textThemeForScript(theme.primaryTextTheme).apply(fontFamilyFallback: fallback),
    );
  }

  /// True while Tamil, Malayalam or Hindi is active (see [applyScript]).
  static bool isIndic = false;

  /// Named here as google_fonts registers them; [scriptFallback] is what loads the files.
  static List<String> _fallback = symbols;

  static List<TextStyle>? _latin;

  /// Tamil, Malayalam and Devanagari need taller lines than Figtree's Latin metrics, and
  /// negative letter-spacing breaks their conjuncts. Called by `LocaleNotifier` on every language
  /// change; the app rebuilds right after, so every screen picks up the adjusted styles.
  static void applyScript(String languageCode) {
    final latin = _latin ??= [
      display, heading, sectionHeading, body, bodySecondary, caption, button,
      headingMedium, bodySmall, labelLarge, labelMedium, buttonSmall, buttonLarge,
    ];
    isIndic = languageCode != 'en';
    _fallback = [
      ...symbols,
      ...switch (languageCode) {
        'ta' => const ['NotoSansTamil_regular'],
        'ml' => const ['NotoSansMalayalam_regular'],
        'hi' => const ['NotoSansDevanagari_regular'],
        _ => const <String>[],
      },
    ];
    final s = latin.map((t) => forScript(t).copyWith(fontFamilyFallback: _fallback)).toList();
    display = s[0];
    heading = s[1];
    sectionHeading = s[2];
    body = s[3];
    bodySecondary = s[4];
    caption = s[5];
    button = s[6];
    headingMedium = s[7];
    bodySmall = s[8];
    labelLarge = s[9];
    labelMedium = s[10];
    buttonSmall = s[11];
    buttonLarge = s[12];
  }

  static TextStyle forScript(TextStyle style) {
    if (!isIndic) return style;
    final height = style.height;
    return style.copyWith(letterSpacing: 0, height: height == null || height < 1.35 ? 1.35 : height);
  }

  static TextTheme _textThemeForScript(TextTheme t) => isIndic
      ? TextTheme(
          displayLarge: t.displayLarge == null ? null : forScript(t.displayLarge!),
          displayMedium: t.displayMedium == null ? null : forScript(t.displayMedium!),
          displaySmall: t.displaySmall == null ? null : forScript(t.displaySmall!),
          headlineLarge: t.headlineLarge == null ? null : forScript(t.headlineLarge!),
          headlineMedium: t.headlineMedium == null ? null : forScript(t.headlineMedium!),
          headlineSmall: t.headlineSmall == null ? null : forScript(t.headlineSmall!),
          titleLarge: t.titleLarge == null ? null : forScript(t.titleLarge!),
          titleMedium: t.titleMedium == null ? null : forScript(t.titleMedium!),
          titleSmall: t.titleSmall == null ? null : forScript(t.titleSmall!),
          bodyLarge: t.bodyLarge == null ? null : forScript(t.bodyLarge!),
          bodyMedium: t.bodyMedium == null ? null : forScript(t.bodyMedium!),
          bodySmall: t.bodySmall == null ? null : forScript(t.bodySmall!),
          labelLarge: t.labelLarge == null ? null : forScript(t.labelLarge!),
          labelMedium: t.labelMedium == null ? null : forScript(t.labelMedium!),
          labelSmall: t.labelSmall == null ? null : forScript(t.labelSmall!),
        )
      : t;

  static TextStyle display = TextStyle(
    fontFamily: headingFamily,
    fontFamilyFallback: symbols,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    height: 1.15,
  );

  static TextStyle heading = TextStyle(
    fontFamily: headingFamily,
    fontFamilyFallback: symbols,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    height: 1.15,
  );

  static TextStyle sectionHeading = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: symbols,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.25,
  );

  static TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: symbols,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static TextStyle bodySecondary = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: symbols,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.5,
  );

  static TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: symbols,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
    height: 1.4,
  );

  static TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: symbols,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );

  // Backward-compatible named styles
  static TextStyle get headingLarge => heading;
  static TextStyle headingMedium = TextStyle(
    fontFamily: headingFamily,
    fontFamilyFallback: symbols,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    height: 1.15,
  );
  static TextStyle get headingSmall => sectionHeading;
  static TextStyle bodySmall = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: symbols,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.4,
  );
  static TextStyle get bodyMedium => body;
  static TextStyle labelLarge = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: symbols,
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );
  static TextStyle labelMedium = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: symbols,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
  );
  static TextStyle buttonSmall = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: symbols,
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );
  static TextStyle get buttonMedium => button;
  static TextStyle buttonLarge = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: symbols,
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );

  /// Tabular font style for metrics, currency, and KPI counters
  static TextStyle tabularNumber({
    double fontSize = 16,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: headingFamily,
      fontFamilyFallback: _fallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextTheme textTheme(
      Color textColor, Color secondaryColor, Color mutedColor) {
    return const TextTheme().copyWith(
      displayLarge: TextStyle(
        fontFamily: headingFamily,
        fontFamilyFallback: symbols,
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: textColor,
        letterSpacing: 0,
        height: 1.15,
      ),
      displayMedium: TextStyle(
        fontFamily: headingFamily,
        fontFamilyFallback: symbols,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: textColor,
        letterSpacing: 0,
        height: 1.15,
      ),
      headlineLarge: TextStyle(
        fontFamily: headingFamily,
        fontFamilyFallback: symbols,
        fontSize: 26,
        fontWeight: FontWeight.w700,
        color: textColor,
        letterSpacing: 0,
        height: 1.15,
      ),
      headlineMedium: TextStyle(
        fontFamily: headingFamily,
        fontFamilyFallback: symbols,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: textColor,
        letterSpacing: 0,
        height: 1.15,
      ),
      // Dialog titles default to headlineSmall; left unset it falls back to the light theme's black
      // text and AlertDialog titles disappear in dark mode.
      headlineSmall: TextStyle(
        fontFamily: headingFamily,
        fontFamilyFallback: symbols,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: textColor,
        letterSpacing: 0,
        height: 1.15,
      ),
      displaySmall: TextStyle(
        fontFamily: headingFamily,
        fontFamilyFallback: symbols,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: textColor,
        letterSpacing: 0,
        height: 1.15,
      ),
      titleLarge: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: symbols,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: textColor,
        letterSpacing: -0.2,
        height: 1.25,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: symbols,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: textColor,
        height: 1.25,
      ),
      titleSmall: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: symbols,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: textColor,
        height: 1.3,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: symbols,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: textColor,
        height: 1.5,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: symbols,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: secondaryColor,
        height: 1.5,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: symbols,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: mutedColor,
        height: 1.4,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: symbols,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      labelMedium: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: symbols,
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: secondaryColor,
      ),
      labelSmall: TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: symbols,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: mutedColor,
      ),
    );
  }
}
