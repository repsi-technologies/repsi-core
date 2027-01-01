import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/personal/views/personal_activity_hub_view.dart';

import 'support/fake_personal.dart';

void main() {
  for (final (size, dark) in const [(Size(390, 1500), false), (Size(320, 1500), true)]) {
    testWidgets('the Activity tab uses plain words and fits (${size.width.toInt()})', (tester) async {
      await pumpPersonal(tester, const PersonalActivityHubView(), FakePersonalRepo(), size: size, dark: dark);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Start a run, walk or ride'), findsOneWidget);
      expect(find.text('Past activities'), findsOneWidget);
      // Two doors with the same name would be a guess.
      expect(find.text('Progress'), findsOneWidget);
      expect(find.textContaining('GPS'), findsNothing);
      expect(tester.takeException(), isNull);
      await snap(tester, 'activity-${size.width.toInt()}${dark ? '-dark' : ''}');
      await tester.pump(const Duration(milliseconds: 10));
    });
  }
}
