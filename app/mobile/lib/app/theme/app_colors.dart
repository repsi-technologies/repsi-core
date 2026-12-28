import 'package:flutter/material.dart';

/// REPSI Design System Color Palette.
/// Derived directly from REPSI's authoritative design tokens (DESIGN.md / globals.css).
class AppColors {
  // ─── Brand & Accent (REPSI orange) ──────────────────────────────────────────
  static const Color primary = Color(0xFFFF6A2B); // Repsi orange: main action and progress
  static const Color primaryHover = Color(0xFFF2581A);
  static const Color primaryDark = Color(0xFFB93C0B); // Link / accent text
  static const Color primarySoft = Color(0xFFFFE4D6);
  static const Color primaryLight = Color(0xFFFFE4D6);

  /// Label on an orange button. White on orange is too hard to read.
  static const Color onPrimary = Color(0xFF0F2B2D);
  /// Secondary buttons.
  static const Color tealSoft = Color(0xFFD9ECE9);

  // ─── Deep teal (hero cards, splash, onboarding) ─────────────────────────────
  // Takes white text. There are no black surfaces.
  static const Color ink = Color(0xFF0F4A4C);
  static const Color inkSurface = Color(0xFF185B5D);
  static const Color inkBorder = Color(0xFF2F7071);
  static const Color inkText = Color(0xFFFFFFFF);
  static const Color inkTextSecondary = Color(0xFFC3DAD7);
  // Orange for words and marks on deep teal, where the normal orange is too dark to read.
  static const Color primaryBright = Color(0xFFFFA27A);
  static const Color whatsapp = Color(0xFF25D366);
  // Soft blue for water and hydration only (bottle, +250 ml).
  static const Color water = Color(0xFF2E9CC0);
  static const Color waterLight = Color(0xFF8FD6E8); // on deep teal

  // ─── Light Surfaces & Neutrals ──────────────────────────────────────────────
  static const Color background = Color(0xFFF2F6F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSecondary = Color(0xFFEDF3F2);
  static const Color surfaceSubtle = Color(0xFFEDF3F2);
  static const Color surfaceHover = Color(0xFFE3EDEB);

  // ─── Light Typography ───────────────────────────────────────────────────────
  static const Color text = Color(0xFF0F3336);
  static const Color textPrimary = Color(0xFF0F3336);
  static const Color textSecondary = Color(0xFF4A6668);
  static const Color textMuted = Color(0xFF587072);
  static const Color textDisabled = Color(0xFF9DB0B0);
  static const Color textTertiary = textMuted;

  // ─── Light Borders & Dividers ───────────────────────────────────────────────
  static const Color border = Color(0xFFDCE7E5);
  static const Color borderLight = Color(0xFFE6EEEC);
  static const Color borderStrong = Color(0xFFA9BFBD);
  static const Color divider = Color(0xFFE3ECEA);

  // ─── Semantic Status (Light) ────────────────────────────────────────────────
  static const Color success = Color(0xFF17774A);
  static const Color successSoft = Color(0xFFD8F1E3);
  static const Color successLight = Color(0xFFD8F1E3);
  static const Color successDark = Color(0xFF17774A);

  static const Color warning = Color(0xFF8A5A00);
  static const Color warningSoft = Color(0xFFFFF0CC);
  static const Color warningLight = Color(0xFFFFF0CC);
  static const Color warningDark = Color(0xFF8A5A00);

  static const Color error = Color(0xFFB4233A);
  static const Color errorSoft = Color(0xFFFFE1E4);
  static const Color errorLight = Color(0xFFFFE1E4);
  static const Color errorDark = Color(0xFFB4233A);

  static const Color info = Color(0xFF1F5F73);
  static const Color infoSoft = Color(0xFFDDEFF4);
  static const Color infoLight = Color(0xFFDDEFF4);

  // ─── Dark Theme ─────────────────────────────────────────────────────────────
  static const Color darkBackground = Color(0xFF0A2224);
  static const Color darkSurface = Color(0xFF123133);
  static const Color darkSurfaceSecondary = Color(0xFF1B4042);
  static const Color darkSurfaceElevated = Color(0xFF1B4042);
  static const Color darkSurfaceSoft = Color(0xFF1B4042);

  static const Color darkPrimary = Color(0xFFFF7A40);
  static const Color darkPrimaryHover = Color(0xFFFF8F5E);
  static const Color darkPrimaryDark = Color(0xFFFFA27A);
  static const Color darkPrimaryLight = Color(0xFFFFA27A);
  static const Color darkPrimarySoft = Color(0xFF45332B); // Warm tint for selected items on dark teal
  static const Color darkOnPrimary = Color(0xFF0F2B2D);

  static const Color darkText = Color(0xFFF3FAF9);
  static const Color darkTextPrimary = Color(0xFFF3FAF9);
  static const Color darkTextSecondary = Color(0xFFB4CBC9);
  static const Color darkTextMuted = Color(0xFF9AB5B3);
  static const Color darkTextDisabled = Color(0xFF6B8785);
  static const Color darkTextTertiary = darkTextMuted;

  static const Color darkBorder = Color(0xFF234A4C);
  static const Color darkBorderStrong = Color(0xFF4A7577);
  static const Color darkDivider = Color(0xFF234A4C);

  static const Color darkSuccess = Color(0xFF4ADE9B);
  static const Color darkSuccessSoft = Color(0x294ADE9B);
  static const Color darkWarning = Color(0xFFF5C84B);
  static const Color darkWarningSoft = Color(0x29F5C84B);
  static const Color darkError = Color(0xFFFF8095);
  static const Color darkErrorSoft = Color(0x29FF8095);
  static const Color darkInfo = Color(0xFF8FD6E8);
  static const Color darkInfoSoft = Color(0x298FD6E8);

  static const Color darkNavigation = darkSurface;

  // ─── Gradients ──────────────────────────────────────────────────────────────
  static const List<Color> brandGradient = [ink, ink];

  /// Hero cards and selected tiles with white text. Flat: the look has no colour blends.
  static const List<Color> energyGradient = [ink, ink];

  /// Hero cards on dark/ink surfaces.
  static const List<Color> inkGradient = [ink, ink];

  // Accent tints for workout categories and charts (readable on light and dark).
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color accentViolet = Color(0xFF8B5CF6);
  static const Color accentTeal = Color(0xFF14B8A6);
  static const Color accentPink = Color(0xFFEC4899);
  static const Color accentAmber = Color(0xFFF59E0B);

  static const List<Color> warmOrangeGradient = [surfaceSecondary, surfaceSecondary];

  static const List<Color> softMintGradient =
      warmOrangeGradient; // Backward-compat

  // ─── Status Badges ──────────────────────────────────────────────────────────
  static const Color badgeActiveBg = Color(0xFFD8F1E3);
  static const Color badgeActiveFg = Color(0xFF17774A);
  static const Color badgeExpiringBg = Color(0xFFFFF0CC);
  static const Color badgeExpiringFg = Color(0xFF8A5A00);
  static const Color badgeExpiredBg = Color(0xFFFFE1E4);
  static const Color badgeExpiredFg = Color(0xFFB4233A);
  static const Color badgeFrozenBg = Color(0xFFDDEFF4);
  static const Color badgeFrozenFg = Color(0xFF1F5F73);
  static const Color badgeCancelledBg = Color(0xFFEDF3F2);
  static const Color badgeCancelledFg = Color(0xFF4A6668);

  // ─── Compatibility Aliases ──────────────────────────────────────────────────
  static const Color lightBackground = background;
  static const Color lightSurface = surface;
  static const Color lightSurfaceElevated = surface;
  static const Color lightText = text;
  static const Color lightTextSecondary = textSecondary;
  static const Color lightTextMuted = textMuted;
  static const Color lightBorder = border;
  static const Color lightBorderStrong = borderStrong;
  static const Color emerald = primary;
  static const Color paleMint = surfaceSecondary;
}

