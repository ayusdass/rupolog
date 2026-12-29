import 'ledger.dart';
import 'money.dart';

String _upiSentence(String upi) => ' You can pay me on UPI at $upi.';

/// The message for one loan, or for everything owed when [date] is null.
String reminder({required String name, required int paise, String? date, required String today, String upi = ''}) {
  final what = date == null ? 'in total from the amounts I lent you' : 'from the amount I lent you on ${dayLabel(date, today: today)}';
  return 'Hi $name, ${rupees(paise)} is still due $what. Could you please send it back when you can?${upi.isEmpty ? '' : _upiSentence(upi)} Thanks!';
}

/// Adds the UPI ID to a message, or takes out the sentence that holds it,
/// keeping the rest of the user's own words.
String toggleUpi(String message, String upi) {
  final sentence = _upiSentence(upi), at = message.indexOf(upi);
  if (at < 0) return message.endsWith(' Thanks!') ? message.replaceFirst(RegExp(r' Thanks!$'), '$sentence Thanks!') : '${message.trimRight()}$sentence';
  final before = message.substring(0, at), after = message.substring(at + upi.length);
  final start = RegExp(r'[.!?]\s+|\n').allMatches(before).lastOrNull?.end ?? 0;
  final end = RegExp(r'[.!?](?=\s|$)|\n').firstMatch(after)?.end ?? after.length;
  final head = message.substring(0, start), tail = after.substring(end);
  return head.isEmpty || head.endsWith('\n') ? '$head${tail.trimLeft()}' : (head + tail.trimLeft()).trimRight();
}

bool validUpi(String text) => RegExp(r'^[\w.\-]{2,256}@[a-zA-Z][a-zA-Z0-9]{1,63}$').hasMatch(text);

/// The number with its country code, Indian when none is given. Null when it
/// cannot be a phone number.
String? internationalNumber(String text) {
  // The bracketed zero in +44 (0)20 is only for calls inside that country.
  var digits = text.replaceAll('(0)', '').replaceAll(RegExp(r'\D'), '');
  final foreign = text.trimLeft().startsWith('+') || digits.startsWith('00');
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (!foreign && digits.length == 10) digits = '91$digits';
  if (!foreign && digits.length == 11 && digits.startsWith('0')) digits = '91${digits.substring(1)}';
  if (digits.startsWith('91')) {
    if (digits.length == 13 && digits[2] == '0') digits = '91${digits.substring(3)}';
    return digits.length == 12 ? '+$digits' : null;
  }
  return foreign && digits.length >= 10 && digits.length <= 15 ? '+$digits' : null;
}
