import 'dart:math';

enum TxType {
  personal('Personal expense', incoming: false, sign: 0),
  lent('Money lent', incoming: false, sign: 1),
  loanRepayment('Loan repayment', incoming: false, sign: 1),
  borrowed('Money borrowed', incoming: true, sign: -1),
  repaymentReceived('Repayment received', incoming: true, sign: -1);

  const TxType(this.label, {required this.incoming, required this.sign});
  final String label;
  final bool incoming;

  /// How it moves the person's balance. Positive means they owe the user.
  final int sign;
  bool get needsPerson => sign != 0;
}

class Tx {
  const Tx({
    required this.id,
    required this.type,
    required this.paise,
    required this.date,
    required this.createdAt,
    this.personId,
    this.merchant = '',
    this.note = '',
  });
  final String id;
  final TxType type;
  final int paise;

  /// Local calendar date, YYYY-MM-DD.
  final String date;
  final String? personId;
  final String merchant, note;
  final int createdAt;
}

class Person {
  const Person({required this.id, required this.name, this.phone = '', this.archived = false});
  final String id, name, phone;
  final bool archived;
}

class Wish {
  const Wish({required this.id, required this.name, required this.paise});
  final String id, name;
  final int paise;
}

int balanceOf(Iterable<Tx> txs, String personId, {String? exceptId}) =>
    txs.fold(0, (sum, t) => t.personId == personId && t.id != exceptId ? sum + t.type.sign * t.paise : sum);

int spentIn(Iterable<Tx> txs, String month) => txs.fold(0, (sum, t) => t.type == TxType.personal && t.date.startsWith(month) ? sum + t.paise : sum);

Map<String, int> _balances(Iterable<Tx> txs) {
  final all = <String, int>{};
  for (final t in txs) {
    if (t.personId case final id?) all[id] = (all[id] ?? 0) + t.type.sign * t.paise;
  }
  return all;
}

/// Different people are never offset against each other.
({int receive, int pay}) totals(Iterable<Tx> txs) {
  final b = _balances(txs).values;
  return (receive: b.where((v) => v > 0).fold(0, (a, v) => a + v), pay: b.where((v) => v < 0).fold(0, (a, v) => a + v));
}

int _byAge(Tx a, Tx b) {
  final d = a.date.compareTo(b.date);
  return d != 0 ? d : a.createdAt.compareTo(b.createdAt);
}

List<Tx> newestFirst(Iterable<Tx> txs) => txs.toList()..sort((a, b) => _byAge(b, a));

/// What is left on each loan. Repayments and borrowings clear the oldest first.
List<({Tx loan, int left})> openLoans(Iterable<Tx> txs, String personId) {
  final mine = txs.where((t) => t.personId == personId);
  int sum(TxType type) => mine.fold(0, (a, t) => t.type == type ? a + t.paise : a);
  var credit = max(0, sum(TxType.repaymentReceived) + sum(TxType.borrowed) - sum(TxType.loanRepayment));
  final open = <({Tx loan, int left})>[];
  for (final loan in mine.where((t) => t.type == TxType.lent).toList()..sort(_byAge)) {
    final cleared = min(credit, loan.paise);
    credit -= cleared;
    if (cleared < loan.paise) open.add((loan: loan, left: loan.paise - cleared));
  }
  return open;
}

/// The most a repayment can be before it would push the balance through zero.
int repaymentRoom(Iterable<Tx> txs, TxType type, String personId, {String? exceptId}) => max(0, -type.sign * balanceOf(txs, personId, exceptId: exceptId));

/// Settles the balance with [draft] and records the rest as a new debt.
List<Tx> splitOverpayment(Tx draft, int room, String excessId) {
  Tx copy(String id, TxType type, int paise) =>
      Tx(id: id, type: type, paise: paise, date: draft.date, personId: draft.personId, note: draft.note, createdAt: draft.createdAt);
  final excess = draft.type == TxType.repaymentReceived ? TxType.borrowed : TxType.lent;
  if (room == 0) return [copy(draft.id, excess, draft.paise)];
  return [copy(draft.id, draft.type, room), copy(excessId, excess, draft.paise - room)];
}

/// People for whom a change would switch who owes whom, or unsettle them.
List<({String personId, int before, int after})> flips(Iterable<Tx> before, Iterable<Tx> after) {
  final a = _balances(before), b = _balances(after);
  return [
    for (final MapEntry(:key, :value) in a.entries)
      if (value.sign * (b[key] ?? 0).sign < 0 || value == 0 && (b[key] ?? 0) != 0) (personId: key, before: value, after: b[key]!),
  ];
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// 5 Dec, or 5 Dec 2025 in another year.
String dayLabel(String date, {required String today}) => '${int.parse(date.substring(8))} ${monthLabel(date.substring(0, 7), today: today)}';

String monthLabel(String month, {required String today}) =>
    _months[int.parse(month.substring(5, 7)) - 1] + (month.substring(0, 4) == today.substring(0, 4) ? '' : ' ${month.substring(0, 4)}');

String isoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
