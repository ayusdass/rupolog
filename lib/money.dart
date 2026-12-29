import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// All money is whole paise. Doubles appear only inside [calculate].
String rupees(int paise) => NumberFormat(paise % 100 == 0 ? '₹#,##,##0' : '₹#,##,##0.00', 'en_IN').format(paise / 100);

/// An outstanding balance: +₹600, −₹250 or ₹0.
String signed(int paise) =>
    '${paise > 0
        ? '+'
        : paise < 0
        ? '−'
        : ''}${rupees(paise.abs())}';

/// The amount as a person would type it, for edit fields.
String plain(int paise) => paise % 100 == 0 ? '${paise ~/ 100}' : (paise / 100).toStringAsFixed(2);

final _noise = RegExp(r'[₹,\s]');
final _amount = RegExp(r'^\d{0,9}(\.\d{0,2})?$');

int? parsePaise(String text) {
  final s = text.replaceAll(_noise, '');
  if (!_amount.hasMatch(s)) return null;
  final [whole, ...rest] = s.split('.');
  final fraction = rest.isEmpty ? '' : rest.first;
  final paise = (int.tryParse(whole) ?? 0) * 100 + int.parse(fraction.padRight(2, '0'));
  return paise > 0 ? paise : null;
}

/// Works out sums like `120+45.50*2` in paise. A trailing sign or point is
/// ignored. Null for an empty or malformed sum, or dividing by zero.
int? calculate(String expression) {
  final e = expression.replaceFirst(RegExp(r'[-+*/.]+$'), '');
  if (!RegExp(r'^\d+(\.\d+)?([-+*/]\d+(\.\d+)?)*$').hasMatch(e)) return null;
  final parts = RegExp(r'[-+*/]|[\d.]+').allMatches(e).map((m) => m[0]!).toList();
  final terms = [double.parse(parts.first)];
  for (var i = 1; i < parts.length; i += 2) {
    final n = double.parse(parts[i + 1]);
    switch (parts[i]) {
      case '*':
        terms.last *= n;
      case '/':
        if (n == 0) return null;
        terms.last /= n;
      case '-':
        terms.add(-n);
      default:
        terms.add(n);
    }
  }
  final total = terms.reduce((a, b) => a + b) * 100;
  return total.isFinite ? total.round() : null;
}

/// Keeps anything but an amount out of a field. [onRefused] gets the reason,
/// or null once the text is fine again.
class AmountFormatter extends TextInputFormatter {
  AmountFormatter(this.onRefused);
  final void Function(String? message) onRefused;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final s = newValue.text.replaceAll(_noise, '');
    if (_amount.hasMatch(s)) {
      onRefused(null);
      return s == newValue.text
          ? newValue
          : TextEditingValue(
              text: s,
              selection: TextSelection.collapsed(offset: s.length),
            );
    }
    onRefused(
      RegExp(r'[^\d.]').hasMatch(s)
          ? 'Only numbers are allowed.'
          : RegExp(r'^\d{10}').hasMatch(s)
          ? 'That amount is too large.'
          : 'Use one decimal point, with up to two digits after it.',
    );
    return oldValue;
  }
}

/// Keeps letters out of a phone number.
class PhoneFormatter extends TextInputFormatter {
  PhoneFormatter(this.onRefused);
  final void Function(String? message) onRefused;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final ok = RegExp(r'^\+?[\d\s-]*$').hasMatch(newValue.text);
    onRefused(ok ? null : 'Only numbers are allowed.');
    return ok ? newValue : oldValue;
  }
}
