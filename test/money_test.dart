import 'package:expensetracker/money.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats rupees with Indian grouping and only real paise', () {
    expect(rupees(12345605), '₹1,23,456.05');
    expect(rupees(60000), '₹600');
    expect(rupees(50), '₹0.50');
    expect(rupees(99999999900), '₹99,99,99,999');
  });

  test('signs outstanding balances', () {
    expect(signed(60000), '+₹600');
    expect(signed(-25000), '−₹250');
    expect(signed(0), '₹0');
  });

  test('parses typed amounts', () {
    expect(parsePaise('1,200'), 120000);
    expect(parsePaise('.5'), 50);
    expect(parsePaise('99.05'), 9905);
    expect(parsePaise('7.'), 700);
    for (final bad in ['', '.', '0', '0.00', 'abc', '12.345', '1.2.3', '-5', '1234567890']) {
      expect(parsePaise(bad), isNull, reason: bad);
    }
  });

  test('plain text for editing round-trips', () {
    expect(plain(24550), '245.50');
    expect(plain(60000), '600');
  });

  test('calculates in the usual order and rounds to paise', () {
    expect(calculate('120+45.50+80'), 24550);
    expect(calculate('3*40+10/4'), 12250);
    expect(calculate('0.1+0.2'), 30);
    expect(calculate('100/3'), 3333);
    expect(calculate('7+'), 700);
    expect(calculate('5-9'), -400);
    expect(calculate('2-3*4'), -1000);
    expect(calculate('5/0'), isNull);
    expect(calculate(''), isNull);
    expect(calculate('1..2'), isNull);
  });

  group('AmountFormatter', () {
    late String? said;
    late AmountFormatter f;
    TextEditingValue type(String from, String to) => f.formatEditUpdate(
      TextEditingValue(
        text: from,
        selection: TextSelection.collapsed(offset: from.length),
      ),
      TextEditingValue(
        text: to,
        selection: TextSelection.collapsed(offset: to.length),
      ),
    );
    setUp(() {
      said = 'untouched';
      f = AmountFormatter((m) => said = m);
    });

    test('refuses letters and says why', () {
      expect(type('250', '250a').text, '250');
      expect(said, 'Only numbers are allowed.');
    });
    test('refuses a third decimal digit and a second point', () {
      expect(type('250.55', '250.555').text, '250.55');
      expect(said, 'Use one decimal point, with up to two digits after it.');
      expect(type('2.5', '2.5.').text, '2.5');
    });
    test('refuses a tenth whole digit', () {
      expect(type('123456789', '1234567890').text, '123456789');
      expect(said, 'That amount is too large.');
    });
    test('accepts numbers, clears the message and cleans a pasted amount', () {
      expect(type('25', '250').text, '250');
      expect(said, isNull);
      expect(type('', '₹1,200').text, '1200');
    });
  });
}
