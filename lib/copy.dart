import 'ledger.dart';
import 'money.dart';
import 'report.dart';
import 'store.dart';

/// Everything in an account as a spreadsheet file, one table under another.
String recordsCsv(AppData data) {
  String name(String? id) => data.person(id)?.name ?? '';
  final rows = <List<String>>[
    ['Transactions', 'money that went out is negative'],
    ['Date', 'Type', 'Amount', 'Person', 'Paid to', 'Category', 'Note', 'Whole bill', 'Split ways', 'Payment number'],
    for (final t in newestFirst(data.txs))
      [
        t.date,
        t.type.label,
        '${t.type.incoming ? '' : '-'}${plain(t.paise)}',
        name(t.personId),
        t.merchant,
        t.category,
        t.note,
        if (t.billPaise case final b?) plain(b) else '',
        '${t.billWays ?? ''}',
        t.reference,
      ],
    [],
    ['People', 'a negative balance is what you owe'],
    ['Name', 'Phone', 'Balance'],
    for (final p in data.people) [p.name, p.phone, _signed(balanceOf(data.txs, p.id))],
    [],
    ['Wishlist'],
    ['Item', 'Price', 'Link'],
    for (final w in data.wishes) [w.name, plain(w.paise), w.link],
    [],
    ['Subscriptions'],
    ['Name', 'Amount', 'Next payment', 'Category'],
    for (final s in data.subscriptions) [s.name, plain(s.paise), s.next, s.category],
    [],
    ['Settings'],
    ['Monthly budget', plain(data.budget)],
    ['UPI ID', data.upi],
  ];
  return _file(rows);
}

/// One month as a spreadsheet file.
String monthCsv(Report r) => _file([
  ['Rupolog', r.name],
  ['Total spent', plain(r.spent)],
  if (r.budget > 0) ['Monthly budget', plain(r.budget)],
  [],
  ['By category'],
  for (final g in r.groups) [g.category, plain(g.paise)],
  [],
  ['Expenses'],
  ['Date', 'Paid to', 'Category', 'Note', 'Amount'],
  for (final t in r.expenses) [t.date, t.merchant, t.category, t.note, plain(t.paise)],
  [],
  ['Loans and repayments', 'money that went out is negative'],
  ['Date', 'Person', 'Type', 'Note', 'Amount'],
  for (final (t, who) in r.loans) [t.date, who, t.type.label, t.note, '${t.type.incoming ? '' : '-'}${plain(t.paise)}'],
]);

// The mark at the start tells Excel that this is Unicode.
String _file(List<List<String>> rows) => '\uFEFF${rows.map((r) => r.map(_cell).join(',')).join('\r\n')}\r\n';

String _signed(int paise) => '${paise < 0 ? '-' : ''}${plain(paise.abs())}';

final _number = RegExp(r'^-?\d+(\.\d+)?$');

/// A spreadsheet would run text that starts like a formula, so that gets an
/// apostrophe in front.
String _cell(String s) {
  final safe = s.startsWith(RegExp(r'[=+\-@\t\r]')) && !_number.hasMatch(s) ? "'$s" : s;
  return safe.contains(RegExp('[",\r\n]')) ? '"${safe.replaceAll('"', '""')}"' : safe;
}
