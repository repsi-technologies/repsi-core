import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/app_theme.dart';

void main() {
  testWidgets('dialog titles are readable in dark and light themes', (tester) async {
    for (final theme in [AppTheme.dark(), AppTheme.light()]) {
      final title = theme.textTheme.headlineSmall!.color!;
      final surface = theme.dialogTheme.backgroundColor!;
      // Title text must clearly differ in brightness from the dialog surface.
      final contrast = (title.computeLuminance() - surface.computeLuminance()).abs();
      expect(contrast, greaterThan(0.4), reason: 'headlineSmall on ${theme.brightness} dialog');
    }
  });
}
