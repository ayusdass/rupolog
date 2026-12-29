import 'package:expensetracker/ledger.dart';
import 'package:flutter_test/flutter_test.dart';

var _n = 0;
Tx tx(TxType type, int rupees, String date, {String? who, String? id, String merchant = '', int? at}) =>
    Tx(id: id ?? 't${++_n}', type: type, paise: rupees * 100, date: date, personId: who, merchant: merchant, createdAt: at ?? ++_n);

void main() {
  final loan = tx(TxType.lent, 1000, '2026-12-05', who: 'rahul', id: 'loan');
  final sample = [
    loan,
    tx(TxType.repaymentReceived, 400, '2026-12-10', who: 'rahul'),
    tx(TxType.borrowed, 250, '2026-12-08', who: 'priya'),
    tx(TxType.lent, 900, '2026-12-02', who: 'kabir'),
  ];
  List<Tx> replace(List<Tx> l, Tx t) => [for (final x in l) x.id == t.id ? t : x];

  test('balances, totals and spending follow the brief', () {
    expect(balanceOf(sample, 'rahul'), 60000);
    expect(balanceOf(sample, 'priya'), -25000);
    expect(balanceOf(sample, 'kabir'), 90000);
    expect(totals(sample), (receive: 150000, pay: -25000));
    expect(spentIn(sample, '2026-12'), 0);
  });

  test('editing a loan updates balance, total and the open loan', () {
    final edited = replace(sample, tx(TxType.lent, 1200, '2026-12-06', who: 'rahul', id: 'loan'));
    expect(balanceOf(edited, 'rahul'), 80000);
    expect(totals(edited).receive, 170000);
    final open = openLoans(edited, 'rahul').single;
    expect((open.loan.date, open.left), ('2026-12-06', 80000));
  });

  test('repaying what I borrowed settles it', () {
    expect(balanceOf([...sample, tx(TxType.loanRepayment, 250, '2026-12-20', who: 'priya')], 'priya'), 0);
  });

  test('people with the same name stay separate', () {
    final l = [...sample, tx(TxType.lent, 50, '2026-12-11', who: 'rahul-2')];
    expect(balanceOf(l, 'rahul'), 60000);
    expect(balanceOf(l, 'rahul-2'), 5000);
  });

  test('open loans clear oldest first and never exceed the net balance', () {
    expect(openLoans([tx(TxType.lent, 1000, '2026-12-01', who: 'a'), tx(TxType.borrowed, 400, '2026-12-02', who: 'a')], 'a').single.left, 60000);
    final two = openLoans([
      tx(TxType.lent, 400, '2026-12-02', who: 'a'),
      tx(TxType.lent, 500, '2026-11-20', who: 'a'),
      tx(TxType.repaymentReceived, 600, '2026-12-05', who: 'a'),
    ], 'a');
    expect((two.single.loan.date, two.single.left), ('2026-12-02', 30000));
    final repaidLoan = [
      tx(TxType.borrowed, 500, '2026-01-01', who: 'a'),
      tx(TxType.loanRepayment, 500, '2026-01-02', who: 'a'),
      tx(TxType.lent, 300, '2026-02-01', who: 'a'),
    ];
    expect(openLoans(repaidLoan, 'a').single.left, 30000);
  });

  test('a repayment has room only up to the balance', () {
    expect(repaymentRoom(sample, TxType.repaymentReceived, 'rahul'), 60000);
    expect(repaymentRoom(sample, TxType.loanRepayment, 'rahul'), 0);
    expect(repaymentRoom(sample, TxType.loanRepayment, 'priya'), 25000);
    expect(repaymentRoom(sample, TxType.repaymentReceived, 'rahul', exceptId: sample[1].id), 100000);
  });

  test('an overpayment splits into a repayment and the excess', () {
    final draft = tx(TxType.repaymentReceived, 700, '2026-12-20', who: 'rahul', id: 'd');
    final split = splitOverpayment(draft, 60000, 'x');
    expect([for (final t in split) (t.id, t.type, t.paise)], [('d', TxType.repaymentReceived, 60000), ('x', TxType.borrowed, 10000)]);
    expect(balanceOf([...sample, ...split], 'rahul'), -10000);
    final none = splitOverpayment(draft, 0, 'x').single;
    expect((none.id, none.type, none.paise), ('d', TxType.borrowed, 70000));
    expect(splitOverpayment(tx(TxType.loanRepayment, 300, '2026-12-20', who: 'priya'), 25000, 'x').last.type, TxType.lent);
  });

  test('reports only changes that switch who owes whom', () {
    final gone = [
      for (final t in sample)
        if (t.id != 'loan') t,
    ];
    expect(flips(sample, gone), [(personId: 'rahul', before: 60000, after: -40000)]);
    expect(flips(sample, replace(sample, tx(TxType.lent, 500, '2026-12-05', who: 'rahul', id: 'loan'))), isEmpty);
  });

  test('moving a purchase changes both months', () {
    final a = [tx(TxType.personal, 600, '2026-12-12', id: 'm')];
    final b = replace(a, tx(TxType.personal, 650, '2026-11-12', id: 'm'));
    expect((spentIn(a, '2026-12'), spentIn(a, '2026-11')), (60000, 0));
    expect((spentIn(b, '2026-12'), spentIn(b, '2026-11')), (0, 65000));
  });

  test('newest first uses the date, then when it was added', () {
    final l = [
      tx(TxType.personal, 1, '2026-12-01', id: 'a', at: 1),
      tx(TxType.personal, 1, '2026-12-01', id: 'b', at: 2),
      tx(TxType.personal, 1, '2026-12-03', id: 'c', at: 0),
    ];
    expect([for (final t in newestFirst(l)) t.id], ['c', 'b', 'a']);
  });

  test('dates read like the design', () {
    expect(dayLabel('2026-12-05', today: '2026-12-29'), '5 Dec');
    expect(dayLabel('2025-12-05', today: '2026-12-29'), '5 Dec 2025');
    expect(monthLabel('2026-11', today: '2026-12-29'), 'Nov');
    expect(monthLabel('2025-11', today: '2026-12-29'), 'Nov 2025');
  });

  test('reports a settled person who would owe or be owed again', () {
    final l = [tx(TxType.lent, 100, '2026-12-01', who: 'a', id: 'x'), tx(TxType.repaymentReceived, 100, '2026-12-02', who: 'a')];
    expect(flips(l, [l.last]), [(personId: 'a', before: 0, after: -10000)]);
    expect(flips(l, l), isEmpty);
  });
}
