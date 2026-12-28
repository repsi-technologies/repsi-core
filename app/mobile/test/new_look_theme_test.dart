import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/app_colors.dart';
import 'package:mobile/app/theme/app_spacing.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/app/theme/app_typography.dart';
import 'package:mobile/app/theme/repsi_palette.dart';

double _contrast(Color fg, Color bg) {
  final solid = Color.alphaBlend(fg, bg);
  final a = solid.computeLuminance(), b = bg.computeLuminance();
  return (max(a, b) + 0.05) / (min(a, b) + 0.05);
}

void main() {
  for (final (name, p) in [('light', RepsiPalette.light), ('dark', RepsiPalette.dark)]) {
    test('$name: words are readable on every surface they sit on', () {
      Color on(Color c) => Color.alphaBlend(c, p.surface);
      final pairs = <String, (Color, Color)>{
        for (final (n, bg) in [('background', p.background), ('surface', p.surface), ('surfaceSubtle', p.surfaceSubtle)]) ...{
          'text on $n': (p.text, bg),
          'textSecondary on $n': (p.textSecondary, bg),
          'textMuted on $n': (p.textMuted, bg),
        },
        'accent text on surface': (p.primaryDark, p.surface),
        'accent text on primarySoft': (p.primaryDark, on(p.primarySoft)),
        'success': (p.success, on(p.successSoft)),
        'warning': (p.warning, on(p.warningSoft)),
        'error': (p.error, on(p.errorSoft)),
        'info': (p.info, on(p.infoSoft)),
        'frozen': (p.badgeFrozenFg, on(p.badgeFrozenBg)),
        'cancelled': (p.badgeCancelledFg, on(p.badgeCancelledBg)),
      };
      for (final MapEntry(key: what, value: (fg, bg)) in pairs.entries) {
        expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: '$what in $name');
      }
    });

    test('$name: surfaces and lines are neutral, so the orange is the only colour', () {
      for (final c in [p.background, p.surface, p.surfaceSubtle, p.border, p.text, AppColors.ink, AppColors.inkSurface]) {
        expect((c.r - c.b).abs(), lessThan(0.005), reason: '$c has a tint');
      }
    });
  }

  test('labels are readable on orange buttons and black cards', () {
    expect(_contrast(AppColors.onPrimary, AppColors.primary), greaterThanOrEqualTo(4.5));
    expect(_contrast(AppColors.onPrimary, AppColors.darkPrimary), greaterThanOrEqualTo(4.5));
    expect(_contrast(Colors.white, AppColors.ink), greaterThanOrEqualTo(4.5));
    expect(_contrast(AppColors.inkTextSecondary, AppColors.ink), greaterThanOrEqualTo(4.5));
    expect(_contrast(AppColors.primaryBright, AppColors.ink), greaterThanOrEqualTo(4.5));
  });

  test('buttons use the orange and its dark label in both themes', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      for (final style in [theme.elevatedButtonTheme.style!, theme.filledButtonTheme.style!]) {
        expect(style.foregroundColor!.resolve({}), AppColors.onPrimary);
        expect(_contrast(style.foregroundColor!.resolve({})!, style.backgroundColor!.resolve({})!), greaterThanOrEqualTo(4.5));
      }
    }
  });

  test('one quiet corner: cards 12, controls 8, badges 6', () {
    expect(AppSpacing.radiusCard, 12);
    expect(AppSpacing.radiusSheet, 16);
    expect([AppSpacing.radiusButton, AppSpacing.radiusInput, AppSpacing.radiusPill], everyElement(8));
    expect(AppSpacing.radiusBadge, 6);
  });

  test('no screen brings back square corners', () {
    final square = RegExp(r'\.circular\(0(\.0)?\)|BorderRadius\.zero|RoundedRectangleBorder\(\)');
    final found = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        if (square.hasMatch(f.readAsStringSync())) f.path,
    ];
    expect(found, isEmpty);
  });

  test('every language keeps the rupee sign and its own script font', () {
    addTearDown(() => AppTypography.applyScript('en'));
    for (final (code, font) in [('ta', 'AnekTamil_regular'), ('ml', 'AnekMalayalam_regular'), ('hi', 'AnekDevanagari_regular')]) {
      AppTypography.applyScript(code);
      expect(AppTypography.body.fontFamilyFallback, ['RepsiSymbols', font]);
      expect(AppTypography.heading.fontFamilyFallback, ['RepsiSymbols', font]);
    }
    AppTypography.applyScript('en');
    expect(AppTypography.body.fontFamilyFallback, ['RepsiSymbols']);
  });
}
