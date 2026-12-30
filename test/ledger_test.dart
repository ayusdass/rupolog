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

  group('stage 2', () {
    var n = 0;
    String id() => 'n${++n}';
    Tx bill(int paise, {String merchant = 'Pizza Place', String note = ''}) =>
        Tx(id: 'd', type: TxType.personal, paise: paise, date: '2026-12-29', merchant: merchant, note: note, category: 'Food', createdAt: 1);

    test('categories are grouped for one month, largest first', () {
      final l = [
        const Tx(id: '1', type: TxType.personal, paise: 100, date: '2026-12-01', category: 'Food', createdAt: 1),
        const Tx(id: '2', type: TxType.personal, paise: 500, date: '2026-12-02', category: 'Bills', createdAt: 1),
        const Tx(id: '3', type: TxType.personal, paise: 50, date: '2026-12-03', category: 'Food', createdAt: 1),
        const Tx(id: '4', type: TxType.personal, paise: 900, date: '2026-11-03', category: 'Food', createdAt: 1),
        const Tx(id: '5', type: TxType.lent, paise: 900, date: '2026-12-03', personId: 'a', createdAt: 1),
        const Tx(id: '6', type: TxType.personal, paise: 10, date: '2026-12-03', createdAt: 1),
      ];
      expect(byCategory(l, '2026-12'), [(category: 'Bills', paise: 500), (category: 'Food', paise: 150), (category: 'Other', paise: 10)]);
    });

    test('a bill I paid is shared equally and I take the odd paise', () {
      final l = splitBill(bill(100000), friends: ['rahul', 'priya'], payer: null, newId: id);
      expect(
        [for (final t in l) (t.type, t.paise, t.personId)],
        [(TxType.personal, 33334, null), (TxType.lent, 33333, 'rahul'), (TxType.lent, 33333, 'priya')],
      );
      expect(l.fold(0, (a, t) => a + t.paise), 100000);
      expect((l.first.id, l.first.category, l.first.merchant), ('d', 'Food', 'Pizza Place'));
      expect({for (final t in l) t.id}.length, 3);
      expect({for (final t in l) (t.billPaise, t.billWays)}, {(100000, 3)});
      expect(l.last.note, 'Pizza Place');
      expect(spentIn(l, '2026-12'), 33334);
    });

    test('when a friend paid, I spend my share and owe it to them', () {
      final l = splitBill(
        bill(90000, note: 'Dinner'),
        friends: ['rahul', 'kabir'],
        payer: 'kabir',
        newId: id,
      );
      expect(
        [for (final t in l) (t.type, t.paise, t.personId, t.note)],
        [(TxType.personal, 30000, null, 'Dinner'), (TxType.borrowed, 30000, 'kabir', 'Dinner')],
      );
    });

    test('a bill too small to share gives nothing to save', () {
      expect(splitBill(bill(2), friends: ['a', 'b'], payer: null, newId: id), isEmpty);
    });

    test('monthly dates return to the 31st after short months', () {
      expect(nextMonthly('2026-12-31', 31), '2027-01-31');
      expect(nextMonthly('2027-01-31', 31), '2027-02-28');
      expect(nextMonthly('2027-02-28', 31), '2027-03-31');
      expect(nextMonthly('2028-01-30', 30), '2028-02-29');
    });

    test('every missed month is added once, with an ID that cannot repeat', () {
      const s = Subscription(id: 's1', name: 'Rent', paise: 500000, next: '2026-10-31', day: 31, category: 'Bills');
      final due = dueEntries(s, '2026-12-31', 9);
      expect(
        [for (final t in due.entries) (t.id, t.date, t.paise, t.merchant, t.category, t.subscriptionId)],
        [
          ('s1_2026-10-31', '2026-10-31', 500000, 'Rent', 'Bills', 's1'),
          ('s1_2026-11-30', '2026-11-30', 500000, 'Rent', 'Bills', 's1'),
          ('s1_2026-12-31', '2026-12-31', 500000, 'Rent', 'Bills', 's1'),
        ],
      );
      expect(due.subscription.next, '2027-01-31');
      expect(dueEntries(due.subscription, '2026-12-31', 9).entries, isEmpty);
    });

    test('budget levels and the moments that warn', () {
      expect(
        [
          for (final s in [0, 11999, 12000, 15000, 15001]) budgetLevel(s, 15000),
        ],
        [BudgetLevel.fine, BudgetLevel.fine, BudgetLevel.close, BudgetLevel.close, BudgetLevel.over],
      );
      expect(budgetAlert(before: 11000, after: 12100, budget: 15000), 'You have used 80% of this month’s budget');
      expect(budgetAlert(before: 12100, after: 12200, budget: 15000), isNull);
      expect(budgetAlert(before: 12200, after: 15100, budget: 15000), 'You are now over this month’s budget');
      expect(budgetAlert(before: 0, after: 15100, budget: 15000), 'You are now over this month’s budget');
      expect(budgetAlert(before: 15100, after: 12000, budget: 15000), isNull);
      expect(budgetAlert(before: 0, after: 500, budget: 0), isNull);
    });

    test('search matches every word in any part', () {
      final l = [
        tx(TxType.lent, 1000, '2026-12-05', who: 'r', id: 'loan'),
        tx(TxType.repaymentReceived, 400, '2026-12-10', who: 'r', id: 'back'),
        const Tx(
          id: 'book',
          type: TxType.personal,
          paise: 245000,
          date: '2026-12-26',
          merchant: 'Book Nook',
          note: 'Gifts <3',
          category: 'Gifts',
          createdAt: 1,
        ),
      ];
      List<String> find(String q) => [for (final t in search(l, q, nameOf: (_) => 'Rahul', today: '2026-12-29')) t.id];
      expect(find(' '), ['book', 'back', 'loan']);
      expect(find('RAHUL'), ['back', 'loan']);
      expect(find('got rahul'), ['back']);
      for (final q in ['₹2,450', '2,450', '2450', '₹2450', '26 dec', 'gifts', '<3', 'nook dec']) {
        expect(find(q), ['book'], reason: q);
      }
      for (final q in ['december', 'dec 2026', '26 december 2026', 'book,nook', 'book, gifts']) {
        expect(find(q), contains('book'), reason: q);
      }
      expect(find('zzz'), isEmpty);
    });
  });
  test('spots a payment that may be saved already', () {
    Tx paid(String id, {int paise = 60000, String date = '2026-12-12', String shop = 'Fresh Mart', String ref = '', int? bill, String? who}) => Tx(
      id: id,
      type: who == null ? TxType.personal : TxType.lent,
      paise: paise,
      date: date,
      merchant: shop,
      reference: ref,
      billPaise: bill,
      personId: who,
      createdAt: 1,
    );
    String? find(Tx draft, List<Tx> saved) => samePayment(saved, draft, nameOf: (id) => id == 'r' ? 'Rahul' : null)?.id;
    expect(find(paid('new'), [paid('a')]), 'a');
    expect(find(paid('new', shop: 'fresh mart '), [paid('a')]), 'a');
    expect(
      find(paid('new', shop: 'Rahul'), [paid('a', shop: '', who: 'r')]),
      'a',
      reason: 'the person paid',
    );
    expect(find(paid('new'), [paid('a', paise: 20000, bill: 60000)]), 'a', reason: 'the whole bill counts');
    expect(
      find(paid('new', paise: 1, ref: '482190'), [paid('a', ref: '482190')]),
      'a',
      reason: 'the same number',
    );
    for (final other in [paid('a', paise: 60001), paid('a', date: '2026-12-13'), paid('a', shop: 'Corner Cafe')]) {
      expect(find(paid('new'), [other]), null);
    }
    expect(
      find(paid('new', shop: ''), [paid('a', shop: '')]),
      'a',
      reason: 'nothing says they differ',
    );
    // Two bank numbers prove two payments; an app's own number proves nothing.
    expect(find(paid('new', ref: '100000000001'), [paid('a', ref: '100000000002')]), null);
    expect(find(paid('new', ref: '100000000001'), [paid('a', ref: 'T2610130827000000')]), 'a');
    expect(find(paid('a'), [paid('a')]), null, reason: 'itself');
    // Saved under a contact's name, the receipt's own name is gone.
    const lent = Tx(id: 'a', type: TxType.lent, paise: 60000, date: '2026-12-12', personId: 'r', createdAt: 5, imported: true);
    expect(find(paid('new', shop: 'RAHUL RAO'), [lent]), 'a');
    // An overpayment is saved in two parts.
    const settled = Tx(id: 'a', type: TxType.repaymentReceived, paise: 50000, date: '2026-12-12', personId: 'r', createdAt: 5, imported: true);
    const extra = Tx(id: 'b', type: TxType.borrowed, paise: 10000, date: '2026-12-12', personId: 'r', createdAt: 5, imported: true);
    expect(find(paid('new', shop: 'RAHUL RAO'), [settled, extra]), 'a');
  });

  test('splitting an imported payment keeps where it came from', () {
    const draft = Tx(id: 'x', type: TxType.personal, paise: 90000, date: '2026-12-12', createdAt: 1, imported: true, reference: '482190');
    const paidBack = Tx(
      id: 'x',
      type: TxType.repaymentReceived,
      paise: 90000,
      date: '2026-12-12',
      createdAt: 1,
      personId: 'r',
      imported: true,
      reference: '482190',
    );
    var n = 0;
    for (final t in [
      ...splitBill(draft, friends: ['r', 's'], payer: null, newId: () => 'n${n++}'),
      ...splitOverpayment(paidBack, 100, 'y'),
    ]) {
      expect((t.imported, t.reference), (true, '482190'), reason: t.id);
    }
  });

  test('compares a month with the same days of the month before', () {
    Tx spent(String date, int rupees) => tx(TxType.personal, rupees, date);
    int? change(List<Tx> l, String month, [String today = '2026-12-10']) => spendingTrend(l, month, today: today);
    // Half way through December only the same days of November count.
    expect(change([spent('2026-11-05', 1000), spent('2026-11-25', 5000), spent('2026-12-03', 880)], '2026-12'), -12);
    expect(change([spent('2026-11-10', 1000), spent('2026-12-10', 1500)], '2026-12'), 50);
    // A finished month is compared as a whole.
    expect(change([spent('2026-10-31', 1000), spent('2026-11-30', 1000)], '2026-11'), 0);
    // The end of a longer month takes in all of the shorter one before.
    expect(change([spent('2027-02-28', 100), spent('2027-03-30', 200)], '2027-03', '2027-03-30'), 100);
    expect(change([spent('2026-12-31', 100), spent('2027-01-31', 50)], '2027-01', '2027-02-01'), -50);
    // Nothing to compare with.
    expect(change([spent('2026-12-03', 880)], '2026-12'), null);
    expect(change([spent('2026-11-25', 5000), spent('2026-12-03', 880)], '2026-12'), null, reason: 'nothing yet by this day');
    expect(change([], '2026-12'), null);
    expect(change([spent('2026-12-01', 500)], '2027-01', '2027-01-02'), null, reason: 'nothing spent yet');
    // Loans are not spending.
    expect(change([tx(TxType.lent, 1000, '2026-11-01', who: 'r'), spent('2026-12-03', 880)], '2026-12'), null);
  });
}
