import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';
import '../sample.dart' as sample;

const amount = 'Amount in rupees';

void main() {
  Future<void> openRahul(WidgetTester t, [String? button]) async {
    await t.tab('People');
    await t.tapOn('Rahul');
    if (button != null) await t.tapOn(button);
  }

  Future<void> editLoan(WidgetTester t) async {
    await openRahul(t);
    await t.tapOn('Gave loan');
    await t.tapOn('Edit');
  }

  testWidgets('starts as a personal expense and can switch to money received', (t) async {
    await pumpApp(t);
    await t.add();
    expect(find.text('Add expense'), findsOneWidget);
    expect(t.widget<OptionRow>(find.widgetWithText(OptionRow, 'Personal')).selected, isTrue);
    expect(find.text('Save expense'), findsOneWidget);
    await t.tapOn('Add expense');
    await t.tapOn('Money received');
    for (final s in ['Add money received', 'Took loan', 'Got back', 'Save']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.text('Personal'), findsNothing);
  });

  testWidgets('saves a purchase', (t) async {
    final d = await pumpApp(t);
    await t.add();
    await t.fill('Paid to', 'Fresh Mart');
    await t.fill(amount, '600');
    await t.fill('Note', 'Groceries');
    await t.tapOn('Save expense');
    final x = newestFirst(d.txs).first;
    expect((x.type, x.paise, x.date, x.merchant, x.note, x.personId), (TxType.personal, 60000, sample.today, 'Fresh Mart', 'Groceries', null));
    expect(find.text('₹13,050'), findsOneWidget);
    expect(find.text('+₹1,500'), findsOneWidget);
  });

  testWidgets('asks only for what is missing', (t) async {
    final d = await pumpApp(t);
    await t.add();
    await t.tapOn('Save expense');
    expect(find.text('Enter an amount above ₹0.'), findsOneWidget);
    await t.fill(amount, '5a');
    expect(find.text('Only numbers are allowed.'), findsOneWidget);
    await t.fill(amount, '50');
    expect(find.text('Only numbers are allowed.'), findsNothing);
    await t.tapOn('Gave loan');
    await t.tapOn('Save');
    expect(find.text('Choose a person.'), findsOneWidget);
    await t.tapOn('Choose person');
    await t.tapOn('Priya');
    await t.tapOn('Save');
    expect(d.txs.length, 19);
    expect(t.balance(d, 'priya'), -20000);
  });

  testWidgets('a new person can be added from the form', (t) async {
    final d = await pumpApp(t);
    await t.add();
    await t.fill(amount, '80');
    await t.tapOn('Gave loan');
    await t.tapOn('Choose person');
    await t.tapOn('Add someone new');
    await t.fill('Name', 'Anita');
    await t.tapOn(find.widgetWithText(PillButton, 'Add person'));
    await t.tapOn('Save');
    final id = d.people.firstWhere((p) => p.name == 'Anita').id;
    expect(t.balance(d, id), 8000);
  });

  testWidgets('an overpayment can be split into two entries', (t) async {
    final d = await pumpApp(t);
    await openRahul(t, 'Record payment');
    await t.fill(amount, '700');
    await t.tapOn('Save');
    expect(find.text('That is ₹100 too much'), findsOneWidget);
    await t.tapOn('Split it into two entries');
    expect(d.txs.length, 20);
    expect(t.balance(d, 'rahul'), -10000);
    expect(find.text('You owe Rahul'), findsOneWidget);
  });

  testWidgets('correcting an overpayment saves nothing', (t) async {
    final d = await pumpApp(t);
    await openRahul(t, 'Record payment');
    await t.fill(amount, '700');
    await t.tapOn('Save');
    await t.tapOn('Correct the amount');
    expect(d.txs.length, 18);
    await t.fill(amount, '600');
    await t.tapOn('Save');
    expect(t.balance(d, 'rahul'), 0);
    expect(find.text('Settled'), findsOneWidget);
  });

  testWidgets('editing changes the same entry', (t) async {
    final d = await pumpApp(t);
    final id = d.txs.firstWhere((x) => x.type == TxType.lent && x.personId == 'rahul').id;
    await editLoan(t);
    expect(find.text('Edit expense'), findsOneWidget);
    await t.fill(amount, '1,200');
    await t.tapOn('Save');
    expect(d.txs.length, 18);
    expect(d.txs.firstWhere((x) => x.id == id).paise, 120000);
    expect(t.balance(d, 'rahul'), 80000);
  });

  testWidgets('a change that switches who owes whom asks first', (t) async {
    final d = await pumpApp(t);
    await editLoan(t);
    await t.fill(amount, '100');
    await t.tapOn('Save');
    expect(find.text('This changes who owes whom'), findsOneWidget);
    expect(find.text('−₹300'), findsOneWidget);
    await t.tapOn('Cancel');
    expect(t.balance(d, 'rahul'), 60000);
    await t.tapOn('Save');
    await t.tapOn('Save anyway');
    expect(t.balance(d, 'rahul'), -30000);
  });

  testWidgets('delete says what will go, then removes it', (t) async {
    final d = await pumpApp(t);
    await t.tapOn('Book Nook');
    await t.tapOn('Edit');
    await t.tapOn('Delete');
    expect(find.textContaining('₹2,450, Book Nook, 26 Dec'), findsOneWidget);
    await t.tapOn('Keep it');
    expect(d.txs.length, 18);
    await t.tapOn('Delete');
    await t.tapOn(find.widgetWithText(PillButton, 'Delete'));
    expect(d.txs.length, 17);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('₹10,000'), findsOneWidget);
  });

  testWidgets('leaving with changes asks, also with the back gesture', (t) async {
    final d = await pumpApp(t);
    await editLoan(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Transaction'), findsOneWidget, reason: 'nothing changed, so it just leaves');
    await t.tapOn('Edit');
    await t.fill(amount, '5');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    await t.tapOn('Keep editing');
    await t.tapLabel('Back');
    await t.tapOn('Leave');
    expect(find.text('Transaction'), findsOneWidget);
    expect(t.balance(d, 'rahul'), 60000);
  });

  testWidgets('two quick taps save once', (t) async {
    final d = await pumpApp(t);
    await t.add();
    await t.fill(amount, '10');
    await t.ensureVisible(find.text('Save expense'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save expense'));
    await t.tap(find.text('Save expense'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(d.txs.length, 19);
    expect(find.text('Overview'), findsOneWidget);
  });

  testWidgets('midnight does not change a chosen date', (t) async {
    var now = '2026-12-29';
    final d = await pumpApp(t, today: () => now);
    await t.add();
    await t.fill(amount, '10');
    now = '2026-12-30';
    await t.tapOn('Save expense');
    expect(newestFirst(d.txs).first.date, '2026-12-29');
  });

  testWidgets('a date in the future is refused', (t) async {
    var now = '2026-12-29';
    final d = await pumpApp(t, today: () => now);
    await t.add();
    await t.fill(amount, '10');
    now = '2026-12-28';
    await t.tapOn('Save expense');
    expect(find.text('Choose a date that is not in the future.'), findsOneWidget);
    expect(d.txs.length, 18);
  });

  testWidgets('an archived person stays on their old entries', (t) async {
    final d = await pumpApp(t);
    d.savePerson(const Person(id: 'neha', name: 'Neha', archived: true));
    await t.tab('Activity');
    await t.scrollUntilVisible(
      find.text('Gave loan · 15 Nov'),
      300,
      scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).first,
    );
    await t.tapOn('Gave loan · 15 Nov');
    await t.tapOn('Edit');
    expect(find.text('Neha'), findsWidgets);
    await t.fill('Note', 'Lunch');
    await t.tapOn('Save');
    expect(d.txs.firstWhere((x) => x.note == 'Lunch').personId, 'neha');
  });

  testWidgets('moving a repayment to someone else warns about the first person too', (t) async {
    Tx x(String id, TxType type, int rupees, String who, int at) =>
        Tx(id: id, type: type, paise: rupees * 100, date: '2026-12-0$at', personId: who, createdAt: at);
    final d = await pumpApp(
      t,
      txs: [
        x('1', TxType.lent, 600, 'rahul', 1),
        x('2', TxType.repaymentReceived, 600, 'rahul', 2),
        x('3', TxType.borrowed, 100, 'rahul', 3),
        x('4', TxType.lent, 500, 'kabir', 4),
      ],
    );
    await openRahul(t);
    await t.tapOn('Got back');
    await t.tapOn('Edit');
    await t.tapOn('Rahul');
    await t.tapOn('Kabir');
    await t.tapOn('Save');
    await t.tapOn('Split it into two entries');
    expect(find.text('This changes who owes whom'), findsOneWidget);
    expect(find.text('+₹500'), findsOneWidget);
    await t.tapOn('Cancel');
    expect((d.txs.length, t.balance(d, 'rahul'), t.balance(d, 'kabir')), (4, -10000, 50000));
    await t.tapOn('Save');
    await t.tapOn('Split it into two entries');
    await t.tapOn('Save anyway');
    expect((d.txs.length, t.balance(d, 'rahul'), t.balance(d, 'kabir')), (5, 50000, -10000));
  });

  testWidgets('the whole amount stays in view while typing', (t) async {
    await pumpApp(t, size: const Size(360, 640), textScale: 2);
    await t.add();
    for (final typed in ['12500', '999999999.99']) {
      await t.fill(amount, typed);
      final box = find.descendant(of: find.bySemanticsLabel(RegExp('^$amount')), matching: find.byType(Scrollable)).first;
      expect(t.state<ScrollableState>(box).position.maxScrollExtent, 0, reason: typed);
    }
  });

  testWidgets('deleting a repaid loan asks before unsettling someone', (t) async {
    final d = await pumpApp(t);
    await t.tab('People');
    await t.tapOn('Neha');
    await t.tapOn('Gave loan');
    await t.tapOn('Edit');
    await t.tapOn('Delete');
    await t.tapOn(find.widgetWithText(PillButton, 'Delete'));
    expect(find.text('This changes who owes whom'), findsOneWidget);
    await t.tapOn('Cancel');
    expect(t.balance(d, 'neha'), 0);
  });

  testWidgets('a message about the amount goes once it is fixed', (t) async {
    await pumpApp(t);
    await t.add();
    await t.tapOn('Save expense');
    expect(find.text('Enter an amount above ₹0.'), findsOneWidget);
    await t.fill(amount, '5');
    expect(find.text('Enter an amount above ₹0.'), findsNothing);
  });

  testWidgets('people are listed by name when choosing one', (t) async {
    await pumpApp(t, people: [...sample.samplePeople.reversed]);
    await t.add();
    await t.tapOn('Gave loan');
    await t.tapOn('Choose person');
    final tops = [
      for (final n in ['Kabir', 'Neha', 'Priya', 'Rahul']) t.getTopLeft(find.text(n)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(tops.toSet().length, 4);
  });

  testWidgets('the keyboard stays away after choosing from a panel', (t) async {
    await pumpApp(t);
    await t.add();
    await t.fill(amount, '250');
    expect(t.testTextInput.isVisible, isTrue);
    await t.tapOn('Category');
    await t.tapOn('Food');
    expect(t.testTextInput.isVisible, isFalse);
  });

  testWidgets('the message about the last save does not cover the next form', (t) async {
    await pumpApp(t);
    await t.add();
    await t.fill(amount, '50');
    await t.ensureVisible(find.text('Save expense'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save expense'));
    await t.pump(const Duration(milliseconds: 700));
    expect(find.text('Saved'), findsWidgets);
    await t.tap(find.bySemanticsLabel('Add transaction').hitTestable());
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Expense'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Saved'), findsNothing);
    expect(find.text('Split with friends').hitTestable(), findsOneWidget);
  });

  testWidgets('+ asks which way the money goes, from the dock and from a person', (t) async {
    final d = await pumpApp(t);
    await t.tapLabel('Add transaction');
    expect(find.text('What are you adding?'), findsOneWidget);
    expect(find.text('Add expense'), findsNothing);
    await t.tapOn('Cancel');
    expect(find.text('Overview'), findsOneWidget);
    await t.add('Money received');
    expect(find.text('Add money received'), findsOneWidget);
    await t.tapLabel('Back');

    bool chosen(String type) => t.widget<OptionRow>(find.widgetWithText(OptionRow, type)).selected;
    await openRahul(t);
    await t.tapOn('Add transaction');
    await t.tapOn('Expense');
    expect(chosen('Gave loan'), isTrue);
    expect(find.text('Rahul'), findsWidgets);
    await t.tapLabel('Back');
    await t.tapOn('Add transaction');
    await t.tapOn('Money received');
    expect(chosen('Got back'), isTrue, reason: 'Rahul owes money');
    await t.fill(amount, '100');
    await t.tapOn('Save');
    expect(t.balance(d, 'rahul'), 50000);
  });

  testWidgets('the + choices fit a small screen with very large text', (t) async {
    await pumpApp(t, size: const Size(320, 640), textScale: 2);
    await t.tapLabel('Add transaction');
    expect(t.takeException(), isNull);
    await t.tapOn('Money received');
    expect(find.text('Add money received'), findsOneWidget);
  });
}
