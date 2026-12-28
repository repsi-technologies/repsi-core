import 'package:flutter/material.dart';

/// REPSI Design System Color Palette.
/// Derived directly from REPSI's authoritative design tokens (DESIGN.md / globals.css).
class AppColors {
  // ─── Brand & Accent (REPSI orange) ──────────────────────────────────────────
  static const Color primary = Color(0xFFFF5A1F); // Repsi orange: main action and progress
  static const Color primaryHover = Color(0xFFE84C12);
  static const Color primaryDark = Color(0xFFB83600); // Link / accent text
  static const Color primarySoft = Color(0xFFFFEFE8);
  static const Color primaryLight = Color(0xFFFFEFE8);

  /// Label on an orange button. White on orange is too hard to read.
  static const Color onPrimary = Color(0xFF0A0A0A);
  /// Secondary buttons (light grey; the name is from an older palette).
  static const Color tealSoft = Color(0xFFECECEC);

  // ─── Black (side menu, hero cards, splash, onboarding) ──────────────────────
  // Takes white text, in the light and the dark theme.
  static const Color ink = Color(0xFF0A0A0A);
  static const Color inkSurface = Color(0xFF1D1D1D);
  static const Color inkBorder = Color(0xFF333333);
  static const Color inkText = Color(0xFFFFFFFF);
  static const Color inkTextSecondary = Color(0xFFC4C4C4);
  // Orange for words and marks on black, as small text, where the lighter tone reads better.
  static const Color primaryBright = Color(0xFFFF8F63);
  static const Color whatsapp = Color(0xFF25D366);
  // Soft blue for water and hydration only (bottle, +250 ml).
  static const Color water = Color(0xFF2E9CC0);
  static const Color waterLight = Color(0xFF8FD6E8); // on black

  // ─── Light Surfaces & Neutrals ──────────────────────────────────────────────
  static const Color background = Color(0xFFF5F5F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSecondary = Color(0xFFF0F0F0);
  static const Color surfaceSubtle = Color(0xFFF0F0F0);
  static const Color surfaceHover = Color(0xFFE8E8E8);

  // ─── Light Typography ───────────────────────────────────────────────────────
  static const Color text = Color(0xFF0A0A0A);
  static const Color textPrimary = Color(0xFF0A0A0A);
  static const Color textSecondary = Color(0xFF5C5C5C);
  static const Color textMuted = Color(0xFF666666);
  static const Color textDisabled = Color(0xFF9E9E9E);
  static const Color textTertiary = textMuted;

  // ─── Light Borders & Dividers ───────────────────────────────────────────────
  static const Color border = Color(0xFFE3E3E3);
  static const Color borderLight = Color(0xFFECECEC);
  static const Color borderStrong = Color(0xFFBDBDBD);
  static const Color divider = Color(0xFFE3E3E3);

  // ─── Semantic Status (Light) ────────────────────────────────────────────────
  static const Color success = Color(0xFF0F6B38);
  static const Color successSoft = Color(0xFFE6F3EA);
  static const Color successLight = Color(0xFFE6F3EA);
  static const Color successDark = Color(0xFF0F6B38);

  static const Color warning = Color(0xFF7A3300);
  static const Color warningSoft = Color(0xFFFFE7DB);
  static const Color warningLight = Color(0xFFFFE7DB);
  static const Color warningDark = Color(0xFF7A3300);

  static const Color error = Color(0xFFB00020);
  static const Color errorSoft = Color(0xFFFBE9EB);
  static const Color errorLight = Color(0xFFFBE9EB);
  static const Color errorDark = Color(0xFFB00020);

  static const Color info = Color(0xFF1F4E66);
  static const Color infoSoft = Color(0xFFE7EFF3);
  static const Color infoLight = Color(0xFFE7EFF3);

  // ─── Dark Theme ─────────────────────────────────────────────────────────────
  static const Color darkBackground = Color(0xFF121212);
  static const Color darkSurface = Color(0xFF1D1D1D);
  static const Color darkSurfaceSecondary = Color(0xFF2A2A2A);
  static const Color darkSurfaceElevated = Color(0xFF2A2A2A);
  static const Color darkSurfaceSoft = Color(0xFF2A2A2A);

  static const Color darkPrimary = Color(0xFFFF5A1F);
  static const Color darkPrimaryHover = Color(0xFFFF7A47);
  static const Color darkPrimaryDark = Color(0xFFFF8F63);
  static const Color darkPrimaryLight = Color(0xFFFF8F63);
  static const Color darkPrimarySoft = Color(0xFF3A2219); // Warm tint for selected items in the dark theme
  static const Color darkOnPrimary = Color(0xFF0A0A0A);

  static const Color darkText = Color(0xFFF5F5F5);
  static const Color darkTextPrimary = Color(0xFFF5F5F5);
  static const Color darkTextSecondary = Color(0xFFB8B8B8);
  static const Color darkTextMuted = Color(0xFFA6A6A6);
  static const Color darkTextDisabled = Color(0xFF757575);
  static const Color darkTextTertiary = darkTextMuted;

  static const Color darkBorder = Color(0xFF333333);
  static const Color darkBorderStrong = Color(0xFF5A5A5A);
  static const Color darkDivider = Color(0xFF333333);

  static const Color darkSuccess = Color(0xFF76D79F);
  static const Color darkSuccessSoft = Color(0x2976D79F);
  static const Color darkWarning = Color(0xFFFFB692);
  static const Color darkWarningSoft = Color(0x29FFB692);
  static const Color darkError = Color(0xFFFF9CA8);
  static const Color darkErrorSoft = Color(0x29FF9CA8);
  static const Color darkInfo = Color(0xFF9CCBE0);
  static const Color darkInfoSoft = Color(0x299CCBE0);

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
  static const Color badgeActiveBg = Color(0xFFE6F3EA);
  static const Color badgeActiveFg = Color(0xFF0F6B38);
  static const Color badgeExpiringBg = Color(0xFFFFE7DB);
  static const Color badgeExpiringFg = Color(0xFF7A3300);
  static const Color badgeExpiredBg = Color(0xFFFBE9EB);
  static const Color badgeExpiredFg = Color(0xFFB00020);
  static const Color badgeFrozenBg = Color(0xFFE7EFF3);
  static const Color badgeFrozenFg = Color(0xFF1F4E66);
  static const Color badgeCancelledBg = Color(0xFFECECEC);
  static const Color badgeCancelledFg = Color(0xFF5C5C5C);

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

