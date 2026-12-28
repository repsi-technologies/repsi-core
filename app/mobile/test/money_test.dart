import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/shared/money.dart';

void main() {
  tearDown(() => Money.use('INR'));

  test('amounts follow the currency of the signed-in business', () {
    expect(Money.format(125000), '₹1,25,000');
    Money.use('gbp');
    expect(Money.format(125000), '£125,000');
    expect(Money.format(49.5), '£49.50');
    Money.use('AED');
    expect(Money.format(1500), 'AED 1,500');
    expect(Money.unit, 'AED');
  });

  test('an amount that carries its own currency keeps it', () {
    Money.use('USD');
    expect(Money.format(299, currency: 'INR'), '₹299');
  });

  test('an unknown or missing currency falls back to rupees', () {
    Money.use('USD');
    Money.use(null);
    expect(Money.code, 'INR');
  });
}
