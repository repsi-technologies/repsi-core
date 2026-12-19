import 'package:flutter/material.dart';

/// REPSI Design System Color Palette.
/// Derived directly from REPSI's authoritative design tokens (DESIGN.md / globals.css).
class AppColors {
  // Accent for marks, selection, progress and charts. Buttons are ink (see AppTheme).
  // ─── Brand & Accent (REPSI orange) ──────────────────────────────────────────
  static const Color primary = Color(0xFFFF5A1F); // REPSI Flame Orange
  static const Color primaryHover = Color(0xFFD9440F);
  static const Color primaryDark = Color(0xFFB8360A); // Link / accent text
  static const Color primarySoft = Color(0xFFEDEDED);
  static const Color primaryLight = Color(0xFFEDEDED);

  // ─── Ink (brand moments: splash, onboarding) ────────────────────────────────
  // Near-black canvas for full-bleed brand screens. Working screens use the dark theme below.
  static const Color ink = Color(0xFF0A0A0A);
  static const Color inkSurface = Color(0xFF191919);
  static const Color inkBorder = Color(0xFF2E2E2E);
  static const Color inkText = Color(0xFFFFFFFF);
  static const Color inkTextSecondary = Color(0xFFB0B0B0);
  // Brighter orange for accent text and marks on ink only: on white it fails contrast, so buttons
  // and links on light surfaces keep `primary`.
  static const Color primaryBright = Color(0xFFFF6A33);
  static const Color whatsapp = Color(0xFF25D366);
  // Soft blue for water and hydration only (bottle, +250 ml).
  static const Color water = Color(0xFF4FA3E8);

  // ─── Light Surfaces & Neutrals ──────────────────────────────────────────────
  static const Color background = Color(0xFFF5F5F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSecondary = Color(0xFFEDEDED);
  static const Color surfaceSubtle = Color(0xFFEDEDED);
  static const Color surfaceHover = Color(0xFFEDEDED);

  // ─── Light Typography ───────────────────────────────────────────────────────
  static const Color text = Color(0xFF111111);
  static const Color textPrimary = Color(0xFF111111);
  static const Color textSecondary = Color(0xFF595959);
  static const Color textMuted = Color(0xFF666666);
  static const Color textDisabled = Color(0xFFA3A3A3);
  static const Color textTertiary = textMuted;

  // ─── Light Borders & Dividers ───────────────────────────────────────────────
  static const Color border = Color(0xFFE0E0E0);
  static const Color borderLight = Color(0xFFE0E0E0);
  static const Color borderStrong = Color(0xFFB8B8B8);
  static const Color divider = Color(0xFFE0E0E0);

  // ─── Semantic Status (Light) ────────────────────────────────────────────────
  static const Color success = Color(0xFF047857);
  static const Color successSoft = Color(0xFFD1FAE5);
  static const Color successLight = Color(0xFFD1FAE5);
  static const Color successDark = Color(0xFF047857);

  static const Color warning = Color(0xFFA16207);
  static const Color warningSoft = Color(0xFFFEF9C3);
  static const Color warningLight = Color(0xFFFEF9C3);
  static const Color warningDark = Color(0xFFA16207);

  static const Color error = Color(0xFFBE123C);
  static const Color errorSoft = Color(0xFFFFE4E6);
  static const Color errorLight = Color(0xFFFFE4E6);
  static const Color errorDark = Color(0xFFBE123C);

  static const Color info = Color(0xFF404040);
  static const Color infoSoft = Color(0xFFEDEDED);
  static const Color infoLight = Color(0xFFEDEDED);

  // ─── Dark Theme ─────────────────────────────────────────────────────────────
  static const Color darkBackground = Color(0xFF0F0F0F);
  static const Color darkSurface = Color(0xFF191919);
  static const Color darkSurfaceSecondary = Color(0xFF262626);
  static const Color darkSurfaceElevated = Color(0xFF262626);
  static const Color darkSurfaceSoft = Color(0xFF262626);

  static const Color darkPrimary = Color(0xFFFF5A1F);
  static const Color darkPrimaryHover = Color(0xFFFF7A47);
  static const Color darkPrimaryDark = Color(0xFFFF8552);
  static const Color darkPrimaryLight = Color(0xFFFF8552);
  static const Color darkPrimarySoft = Color(0xFF2E2E2E); // 18% Flame Orange tint
  static const Color darkOnPrimary = Color(0xFFFFFFFF);

  static const Color darkText = Color(0xFFFFFFFF);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFFB0B0B0);
  static const Color darkTextMuted = Color(0xFFA3A3A3);
  static const Color darkTextDisabled = Color(0xFF707070);
  static const Color darkTextTertiary = darkTextMuted;

  static const Color darkBorder = Color(0xFF2E2E2E);
  static const Color darkBorderStrong = Color(0xFF4D4D4D);
  static const Color darkDivider = Color(0xFF2E2E2E);

  static const Color darkSuccess = Color(0xFF34D399);
  static const Color darkSuccessSoft = Color(0x2934D399);
  static const Color darkWarning = Color(0xFFFACC15);
  static const Color darkWarningSoft = Color(0x29FACC15);
  static const Color darkError = Color(0xFFF43F5E);
  static const Color darkErrorSoft = Color(0x29F43F5E);
  static const Color darkInfo = Color(0xFFC4C4C4);
  static const Color darkInfoSoft = Color(0x29FFFFFF);

  static const Color darkNavigation = darkSurface;

  // ─── Gradients ──────────────────────────────────────────────────────────────
  static const List<Color> brandGradient = [Color(0xFFE04A12), Color(0xFFE04A12)];

  /// Hero cards and progress rings. Flat: the look has no colour blends.
  static const List<Color> energyGradient = [Color(0xFFE04A12), Color(0xFFE04A12)];

  /// Hero cards on dark/ink surfaces.
  static const List<Color> inkGradient = [Color(0xFF111111), Color(0xFF111111)];

  // Accent tints for workout categories and charts (readable on light and dark).
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color accentViolet = Color(0xFF8B5CF6);
  static const Color accentTeal = Color(0xFF14B8A6);
  static const Color accentPink = Color(0xFFEC4899);
  static const Color accentAmber = Color(0xFFF59E0B);

  static const List<Color> warmOrangeGradient = [Color(0xFFEDEDED), Color(0xFFEDEDED)];

  static const List<Color> softMintGradient =
      warmOrangeGradient; // Backward-compat

  // ─── Status Badges ──────────────────────────────────────────────────────────
  static const Color badgeActiveBg = Color(0xFFD1FAE5);
  static const Color badgeActiveFg = Color(0xFF047857);
  static const Color badgeExpiringBg = Color(0xFFFEF9C3);
  static const Color badgeExpiringFg = Color(0xFFA16207);
  static const Color badgeExpiredBg = Color(0xFFFFE4E6);
  static const Color badgeExpiredFg = Color(0xFFBE123C);
  static const Color badgeFrozenBg = Color(0xFFEDEDED);
  static const Color badgeFrozenFg = Color(0xFF404040);
  static const Color badgeCancelledBg = Color(0xFFEDEDED);
  static const Color badgeCancelledFg = Color(0xFF404040);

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

