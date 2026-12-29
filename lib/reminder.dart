import 'ledger.dart';
import 'money.dart';

String _upiSentence(String upi) => ' You can pay me on UPI at $upi.';

/// The message for one loan, or for everything owed when [date] is null.
String reminder({required String name, required int paise, String? date, required String today, String upi = ''}) {
  final what = date == null ? 'in total from the amounts I lent you' : 'from the amount I lent you on ${dayLabel(date, today: today)}';
  return 'Hi $name, ${rupees(paise)} is still due $what. Could you please send it back when you can?${upi.isEmpty ? '' : _upiSentence(upi)} Thanks!';
}

/// Adds the UPI ID to a message, or takes it out, keeping the user's own words.
String toggleUpi(String message, String upi) {
  final sentence = _upiSentence(upi);
  if (message.contains(sentence)) return message.replaceFirst(sentence, '');
  if (message.contains(upi)) return message.replaceAll(upi, '').trim();
  return message.endsWith(' Thanks!') ? message.replaceFirst(RegExp(r' Thanks!$'), '$sentence Thanks!') : '${message.trimRight()}$sentence';
}

bool validUpi(String text) => RegExp(r'^[\w.\-]{2,256}@[a-zA-Z][a-zA-Z0-9]{1,63}$').hasMatch(text);

/// The number with its country code, Indian when none is given. Null when it
/// cannot be a phone number.
String? internationalNumber(String text) {
  final digits = text.replaceAll(RegExp(r'\D'), '');
  final foreign = text.trimLeft().startsWith('+')
      ? digits
      : digits.startsWith('00')
      ? digits.substring(2)
      : null;
  if (foreign != null) {
    final n = foreign.startsWith('910') && foreign.length == 13 ? '91${foreign.substring(3)}' : foreign;
    return n.length >= 10 && n.length <= 15 ? '+$n' : null;
  }
  if (digits.length == 10) return '+91$digits';
  if (digits.length == 11 && digits.startsWith('0')) return '+91${digits.substring(1)}';
  return digits.length == 12 && digits.startsWith('91') ? '+$digits' : null;
}
