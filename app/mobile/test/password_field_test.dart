import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/shared/widgets/repsi_text_field.dart';

void main() {
  Future<(Finder, TextEditingController)> open(WidgetTester tester) async {
    final password = TextEditingController();
    addTearDown(password.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AutofillGroup(
          child: Column(children: [
            const RepsiTextField(label: 'Email', autofillHints: [AutofillHints.username]),
            RepsiTextField(
                label: 'Password', controller: password, isPassword: true, autofillHints: const [AutofillHints.password]),
          ]),
        ),
      ),
    ));
    final box = find.byType(EditableText).last;
    await tester.tap(box);
    await tester.pumpAndSettle();
    await tester.enterText(box, 'secret12');
    password.selection = const TextSelection.collapsed(offset: 3);
    await tester.pumpAndSettle();
    tester.testTextInput.log.clear();
    return (box, password);
  }

  Future<List<String>> tapEye(WidgetTester tester) async {
    tester.testTextInput.log.clear();
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    return tester.testTextInput.log.map((c) => c.method).toList();
  }

  // In a browser a box changed while it is open goes dead once it is left (nothing can be typed or
  // deleted), so the eye must close it, change it and open it again.
  testWidgets('in a browser, the eye closes and reopens the box and keeps the cursor', (tester) async {
    RepsiTextField.reopenOnToggle = true;
    addTearDown(() => RepsiTextField.reopenOnToggle = false);
    final (box, password) = await open(tester);
    for (final hidden in [false, true]) {
      final sent = await tapEye(tester);
      expect(tester.widget<EditableText>(box).obscureText, hidden);
      expect(sent, isNot(contains('TextInput.updateConfig')));
      expect(sent.indexOf('TextInput.clearClient'), isNonNegative);
      expect(sent.lastIndexOf('TextInput.setClient'), greaterThan(sent.indexOf('TextInput.clearClient')));
      expect(tester.widget<EditableText>(box).focusNode.hasFocus, isTrue);
      expect(password.text, 'secret12');
      expect(password.selection, const TextSelection.collapsed(offset: 3));
    }
  });

  testWidgets('in the phone app, the eye leaves the keyboard open', (tester) async {
    final (box, password) = await open(tester);
    final sent = await tapEye(tester);
    expect(tester.widget<EditableText>(box).obscureText, isFalse);
    expect(sent, isNot(contains('TextInput.clearClient')));
    expect(password.selection, const TextSelection.collapsed(offset: 3));
  });
}
