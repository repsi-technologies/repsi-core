import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/api/api_error.dart';
import 'package:mobile/features/gym_admin/data/member_sections.dart';

void main() {
  test('sections parse from the API and labels resolve by key', () {
    final custom = MemberSection.fromJson(
        {'key': 'day_scholar_18_21', 'label': 'Day scholar 18-21', 'fee_exempt': false, 'builtin': false});
    final sections = [...MemberSection.builtins, custom];
    expect(MemberSection.labelFor('day_scholar_18_21', sections), 'Day scholar 18-21');
    expect(MemberSection.labelFor('hosteller', sections), 'Hosteller');
    expect(MemberSection.labelFor(null, sections), 'General');
    // A key the list doesn't know (archived, or list not loaded) still reads like words.
    expect(MemberSection.labelFor('morning_batch', MemberSection.builtins), 'Morning batch');
    expect(MemberSection.builtins.firstWhere((s) => s.key == 'hosteller').feeExempt, isTrue);
    expect(custom.isActive, isTrue);
  });

  test('validation messages are readable', () {
    expect(
      friendlyValidationMessage('value is not a valid email address: The part after the @-sign is a special-use name'),
      'Enter a valid email address you can receive mail at.',
    );
    expect(friendlyValidationMessage('Value error, password too short'), 'Password too short.');
    expect(friendlyValidationMessage('Field required'), 'Please fill in all required fields.');
  });
}
