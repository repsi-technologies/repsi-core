import 'package:intl/intl.dart';

/// Money and counts the way the signed-in business writes them. Every screen that shows an amount
/// goes through here, so a studio in London sees £1,500 and a gym in Coimbatore sees ₹1,25,000.
///
/// [use] is called whenever the session changes (AuthNotifier) and when the owner changes the
/// currency in settings.
abstract final class Money {
  static String _code = 'INR';

  /// ISO code, e.g. "INR".
  static String get code => _code;

  static void use(String? code) {
    final c = (code ?? '').trim().toUpperCase();
    _code = c.length == 3 ? c : 'INR';
  }

  /// Currencies an owner can charge members in.
  static const currencies = [
    ('INR', 'Indian rupee'),
    ('USD', 'US dollar'),
    ('EUR', 'Euro'),
    ('GBP', 'British pound'),
    ('AED', 'UAE dirham'),
    ('SAR', 'Saudi riyal'),
    ('QAR', 'Qatari riyal'),
    ('SGD', 'Singapore dollar'),
    ('MYR', 'Malaysian ringgit'),
    ('LKR', 'Sri Lankan rupee'),
    ('AUD', 'Australian dollar'),
    ('NZD', 'New Zealand dollar'),
    ('CAD', 'Canadian dollar'),
    ('ZAR', 'South African rand'),
  ];

  static const _symbols = {
    'INR': '₹',
    'USD': r'$',
    'EUR': '€',
    'GBP': '£',
    'AUD': r'A$',
    'NZD': r'NZ$',
    'CAD': r'C$',
    'SGD': r'S$',
  };

  /// "₹", "$", or "AED " with the space a letter code needs before the number.
  static String symbolOf(String code) => _symbols[code.toUpperCase()] ?? '${code.toUpperCase()} ';

  static String get symbol => symbolOf(_code);

  /// For field labels: "Amount (₹)", "Amount (AED)".
  static String get unit => symbol.trim();

  static String _locale(String code) => code == 'INR' ? 'en_IN' : 'en_US';

  /// ₹1,500 or $49.50: cents only when there are any. [currency] is for an amount that carries its own.
  static String format(num value, {String? currency}) {
    final c = (currency ?? _code).toUpperCase();
    final whole = (value - value.round()).abs() < 0.005;
    return NumberFormat.currency(locale: _locale(c), symbol: symbolOf(c), decimalDigits: whole ? 0 : 2).format(value);
  }

  /// Headline figures: no cents.
  static String whole(num value) => format(value.round());

  /// ₹1.2L, $4.5K: for charts and tight tiles.
  static String compact(num value) =>
      NumberFormat.compactCurrency(locale: _locale(_code), symbol: symbol, decimalDigits: value.abs() < 1000 ? 0 : 1).format(value);

  /// 1,250 people, grouped the way the business reads numbers.
  static String count(num value) => NumberFormat.decimalPattern(_locale(_code)).format(value);
}
