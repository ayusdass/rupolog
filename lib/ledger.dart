import 'dart:math';

import 'money.dart';

enum TxType {
  personal('Personal', incoming: false, sign: 0),
  lent('Gave loan', incoming: false, sign: 1),
  loanRepayment('Paid back', incoming: false, sign: 1),
  borrowed('Took loan', incoming: true, sign: -1),
  repaymentReceived('Got back', incoming: true, sign: -1);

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
    this.category = '',
    this.billPaise,
    this.billWays,
    this.subscriptionId,
    this.imported = false,
    this.reference = '',
  });
  final String id;
  final TxType type;
  final int paise;

  /// Local calendar date, YYYY-MM-DD.
  final String date;
  final String? personId;
  final String merchant, note;
  final int createdAt;

  /// Personal expenses only; empty counts as Other.
  final String category;

  /// The whole bill and how many shared it, when this is one share.
  final int? billPaise, billWays;
  final String? subscriptionId;

  /// Whether it came from a shared receipt, and that payment's number.
  final bool imported;
  final String reference;
}

const categories = ['Food', 'Groceries', 'Travel', 'Shopping', 'Bills', 'Health', 'Fun', 'Gifts', 'Other'];

/// A payment that repeats on [day] each month. It is recorded, never paid.
class Subscription {
  const Subscription({required this.id, required this.name, required this.paise, required this.next, required this.day, required this.category});
  final String id, name, next, category;
  final int paise, day;
}

class Person {
  const Person({required this.id, required this.name, this.phone = '', this.archived = false});
  final String id, name, phone;
  final bool archived;
}

class Wish {
  const Wish({required this.id, required this.name, required this.paise, this.link = ''});
  final String id, name;
  final int paise;

  /// Where it can be bought, or empty.
  final String link;
}

int balanceOf(Iterable<Tx> txs, String personId, {String? exceptId}) =>
    txs.fold(0, (sum, t) => t.personId == personId && t.id != exceptId ? sum + t.type.sign * t.paise : sum);

int spentIn(Iterable<Tx> txs, String month) => txs.fold(0, (sum, t) => t.type == TxType.personal && t.date.startsWith(month) ? sum + t.paise : sum);

String monthBefore(String month) => DateTime(int.parse(month.substring(0, 4)), int.parse(month.substring(5, 7)) - 1).toIso8601String().substring(0, 7);

/// The month's spending against the month before, in percent. A month still
/// running is compared with the same days. Null with nothing to compare.
int? spendingTrend(Iterable<Tx> txs, String month, {required String today}) {
  final before = monthBefore(month);
  final lastDay = today.startsWith(month) ? today.substring(8) : '31';
  final soFar = txs.where((t) => t.date.substring(8).compareTo(lastDay) <= 0);
  final then = spentIn(soFar, before), now = spentIn(soFar, month);
  return then == 0 || now == 0 ? null : ((now - then) * 100 / then).round();
}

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
  Tx copy(String id, TxType type, int paise) => Tx(
    id: id,
    type: type,
    paise: paise,
    date: draft.date,
    personId: draft.personId,
    note: draft.note,
    createdAt: draft.createdAt,
    imported: draft.imported,
    reference: draft.reference,
  );
  final excess = draft.type == TxType.repaymentReceived ? TxType.borrowed : TxType.lent;
  if (room == 0) return [copy(draft.id, excess, draft.paise)];
  return [copy(draft.id, draft.type, room), copy(excessId, excess, draft.paise - room)];
}

/// A saved entry that looks like the imported payment [draft].
Tx? samePayment(Iterable<Tx> txs, Tx draft, {required String? Function(String? personId) nameOf}) {
  final bankNumber = RegExp(r'^\d{12}$');
  String who(Tx t) => (nameOf(t.personId) ?? t.merchant).trim().toLowerCase();
  // An overpayment was saved in two parts, at the same moment.
  int whole(Tx t) =>
      t.billPaise ??
      (t.imported ? txs.where((x) => x.imported && x.createdAt == t.createdAt && x.personId == t.personId).fold<int>(0, (a, x) => a + x.paise) : t.paise);
  bool same(Tx t) {
    if (t.reference.isNotEmpty && t.reference == draft.reference) return true;
    // Banks number every payment, so two such numbers are two payments.
    if (bankNumber.hasMatch(t.reference) && bankNumber.hasMatch(draft.reference)) return false;
    // An imported one may be saved under a contact's name, not the receipt's.
    return t.date == draft.date && whole(t) == draft.paise && (t.imported || who(t) == who(draft));
  }

  return txs.where((t) => t.id != draft.id && same(t)).firstOrNull;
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
const monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

String dayLabel(String date, {required String today}) => '${int.parse(date.substring(8))} ${monthLabel(date.substring(0, 7), today: today)}';

String monthLabel(String month, {required String today}) =>
    _months[int.parse(month.substring(5, 7)) - 1] + (month.substring(0, 4) == today.substring(0, 4) ? '' : ' ${month.substring(0, 4)}');

/// One month's spending by category, largest first.
List<({String category, int paise})> byCategory(Iterable<Tx> txs, String month) {
  final sums = <String, int>{};
  for (final t in txs) {
    if (t.type != TxType.personal || !t.date.startsWith(month)) continue;
    final c = t.category.isEmpty ? 'Other' : t.category;
    sums[c] = (sums[c] ?? 0) + t.paise;
  }
  return [for (final MapEntry(:key, :value) in sums.entries) (category: key, paise: value)]..sort((a, b) => b.paise.compareTo(a.paise));
}

/// Shares a bill equally. Whoever paid takes the odd paise.
({int each, int payer}) equalShares(int paise, int ways) => (each: paise ~/ ways, payer: paise - paise ~/ ways * (ways - 1));

/// The entries for a shared bill: the user's own share as spending, and what
/// is owed between them and the others. A null [payer] is the user. Empty when
/// the bill is too small to share.
List<Tx> splitBill(Tx draft, {required List<String> friends, required String? payer, required String Function() newId}) {
  final ways = friends.length + 1, share = equalShares(draft.paise, ways);
  if (share.each == 0) return const [];
  final about = [draft.note, draft.merchant, 'Split bill'].firstWhere((s) => s.isNotEmpty);
  Tx debt(TxType type, String person) => Tx(
    id: newId(),
    type: type,
    paise: share.each,
    date: draft.date,
    personId: person,
    note: about,
    billPaise: draft.paise,
    billWays: ways,
    createdAt: draft.createdAt,
    imported: draft.imported,
    reference: draft.reference,
  );
  return [
    Tx(
      id: draft.id,
      type: TxType.personal,
      paise: payer == null ? share.payer : share.each,
      date: draft.date,
      merchant: draft.merchant,
      note: draft.note,
      category: draft.category,
      billPaise: draft.paise,
      billWays: ways,
      createdAt: draft.createdAt,
      imported: draft.imported,
      reference: draft.reference,
    ),
    if (payer == null) ...[for (final f in friends) debt(TxType.lent, f)] else debt(TxType.borrowed, payer),
  ];
}

/// The same [day] next month, or that month's last day when it is shorter.
String nextMonthly(String date, int day) {
  final d = DateTime.parse(date), last = DateTime(d.year, d.month + 2, 0).day;
  return isoDate(DateTime(d.year, d.month + 1, min(day, last)));
}

/// Every payment due by [today], and the subscription moved past it. The IDs
/// come from the date, so a second phone cannot add the same one twice.
({List<Tx> entries, Subscription subscription}) dueEntries(Subscription s, String today, int createdAt) {
  final entries = <Tx>[];
  var next = s.next;
  while (next.compareTo(today) <= 0) {
    entries.add(
      Tx(
        id: '${s.id}_$next',
        type: TxType.personal,
        paise: s.paise,
        date: next,
        merchant: s.name,
        category: s.category,
        subscriptionId: s.id,
        createdAt: createdAt,
      ),
    );
    next = nextMonthly(next, s.day);
  }
  return (entries: entries, subscription: Subscription(id: s.id, name: s.name, paise: s.paise, next: next, day: s.day, category: s.category));
}

enum BudgetLevel { fine, close, over }

BudgetLevel budgetLevel(int spent, int budget) => spent > budget
    ? BudgetLevel.over
    : spent * 5 >= budget * 4
    ? BudgetLevel.close
    : BudgetLevel.fine;

/// A message for the save that crosses 80% or 100%, and only that one.
String? budgetAlert({required int before, required int after, required int budget}) {
  if (budget == 0 || after <= before) return null;
  final was = budgetLevel(before, budget), now = budgetLevel(after, budget);
  if (was == now) return null;
  return now == BudgetLevel.over ? 'You are now over this month’s budget' : 'You have used ${after * 100 ~/ budget}% of this month’s budget';
}

const _fullMonths = ['january', 'february', 'march', 'april', 'may', 'june', 'july', 'august', 'september', 'october', 'november', 'december'];

/// Entries that contain every word of [query], newest first. Commas inside
/// numbers are ignored, and a month's full name and the year also match.
List<Tx> search(Iterable<Tx> txs, String query, {required String? Function(String id) nameOf, required String today}) {
  String clean(String s) => s.toLowerCase().replaceAll('₹', '').replaceAll(RegExp(r'(?<=\d),(?=\d)'), '');
  final words = clean(query).split(RegExp(r'[\s,]+')).where((w) => w.isNotEmpty);
  return newestFirst(
    txs.where((t) {
      final person = t.personId, year = t.date.substring(0, 4), month = _fullMonths[int.parse(t.date.substring(5, 7)) - 1];
      final text = clean(
        [t.merchant, if (person != null) nameOf(person) ?? '', t.note, t.type.label, t.category, dayLabel(t.date, today: today), rupees(t.paise)].join(' '),
      );
      return words.every((w) => text.contains(w) || w == year || w.length > 2 && month.startsWith(w));
    }),
  );
}

String isoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
