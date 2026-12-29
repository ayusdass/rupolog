import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/screens/common.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  List<String> rows(WidgetTester t) => [
    for (final r in t.widgetList<RowTile>(find.descendant(of: find.byType(TxRow), matching: find.byType(RowTile)))) r.title,
  ];

  testWidgets('Home shows the totals and the five newest transactions', (t) async {
    await pumpApp(t);
    for (final s in ['Spent this month', '₹12,450', '+₹1,500', '−₹250', 'Recent transactions']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(rows(t), ['Book Nook', 'Corner Cafe', 'Star Cinema', 'Green Basket', 'Rahul']);
    expect(find.text('Repayment received · 10 Dec'), findsOneWidget);
  });

  testWidgets('choosing a month changes spending only', (t) async {
    await pumpApp(t);
    await t.tapOn('Spent this month');
    await t.tapOn('Nov');
    for (final s in ['Spent in Nov', '₹7,920', '+₹1,500', '−₹250']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(rows(t).first, 'Book Nook');
    await t.tapOn('Personal expenses');
    expect(rows(t), ['Train tickets', 'Green Basket', 'Electricity bill']);
    expect(find.text('Add purchase'), findsOneWidget);
  });

  testWidgets('See all opens the full history by month', (t) async {
    final d = await pumpApp(t);
    await t.tapOn('See all');
    expect(find.text('Dec'), findsOneWidget);
    await t.scrollUntilVisible(find.text('₹1,980'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Nov'), findsOneWidget);
    expect(d.txs.length, 18);
  });

  testWidgets('a row opens its transaction', (t) async {
    await pumpApp(t);
    await t.tapOn('Rahul');
    for (final s in ['Received from Rahul', '₹400', '10 Dec', 'Repayment received', 'Edit']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
  });

  testWidgets('a new account explains what to do', (t) async {
    await pumpApp(t, txs: [], people: [], wishes: []);
    expect(find.text('No transactions yet. Tap + to add your first.'), findsOneWidget);
    expect(find.text('See all'), findsNothing);
    await t.tab('Activity');
    expect(find.text('No transactions yet. Tap + to add your first.'), findsOneWidget);
    await t.tab('People');
    expect(find.text('Add someone you lend to or borrow from.'), findsOneWidget);
    await t.tab('Wishlist');
    expect(find.text('Add something you want to buy later.'), findsOneWidget);
  });

  testWidgets('long names, huge amounts and large text fit a small phone', (t) async {
    const name = 'Venkatanarasimharajuvaripeta Subrahmanyam Chandrasekharan Rao';
    const big = 99999999900;
    await pumpApp(
      t,
      size: const Size(360, 640),
      textScale: 2,
      people: const [Person(id: 'x', name: name)],
      txs: const [
        Tx(id: '1', type: TxType.lent, paise: big, date: '2026-12-01', personId: 'x', note: name, createdAt: 1),
        Tx(id: '2', type: TxType.personal, paise: big, date: '2026-12-01', merchant: name, note: name, createdAt: 2),
      ],
      wishes: const [Wish(id: 'w', name: name, paise: big)],
      budget: big - 100,
      subscriptions: const [Subscription(id: 's', name: name, paise: big, next: '2027-01-31', day: 31, category: 'Groceries')],
    );
    for (final tab in ['Activity', 'People', 'Wishlist', 'Home']) {
      await t.tab(tab);
      expect(t.takeException(), isNull, reason: tab);
    }
    await t.tapOn('Personal expenses');
    expect(t.takeException(), isNull);
    await t.tapOn('Subscriptions');
    expect(t.takeException(), isNull, reason: 'Subscriptions');
    await t.tapOn(find.text(name));
    expect(t.takeException(), isNull, reason: 'edit subscription');
    await t.tapOn('Cancel');
    await t.tapLabel('Back');
    await t.tapOn('Add purchase');
    await t.fill('Amount in rupees', '999999999');
    await t.tapOn('Split with friends');
    await t.tapOn(find.text(name));
    expect(t.takeException(), isNull, reason: 'split');
    await t.tapOn('Done');
    expect(t.takeException(), isNull, reason: 'split on the form');
    await t.tapLabel('Back');
    await t.tapOn('Leave');
    await t.tapLabel('Back');
    await t.tab('People');
    await t.tapOn(find.text(name));
    expect(t.takeException(), isNull);
    await t.tapOn('Add transaction');
    expect(t.takeException(), isNull);
    await t.tapOn('Add expense');
    await t.tapOn('Money received');
    expect(t.takeException(), isNull, reason: 'Received from');
    expect(t.getSize(find.bySemanticsLabel(RegExp('^Received from'))).width, greaterThan(150), reason: 'room for the name');
    expect(find.byType(FieldWarning), findsNothing);
  });

  Future<void> leaveAndReturn(WidgetTester t) async {
    for (final s in ['inactive', 'hidden', 'paused', 'hidden', 'inactive', 'resumed']) {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.values.byName(s));
    }
    await t.pumpAndSettle();
  }

  testWidgets('a new month starts fresh when the app is opened again', (t) async {
    var now = '2026-12-31';
    await pumpApp(t, today: () => now);
    now = '2027-01-01';
    await leaveAndReturn(t);
    expect(find.text('Spent this month'), findsOneWidget);
    expect(find.text('₹0'), findsOneWidget);
    expect(find.text('+₹1,500'), findsOneWidget);
  });

  testWidgets('a month the user chose is kept', (t) async {
    var now = '2026-12-31';
    await pumpApp(t, today: () => now);
    await t.tapOn('Spent this month');
    await t.tapOn('Nov');
    now = '2027-01-01';
    await leaveAndReturn(t);
    expect(find.text('Spent in Nov 2026'), findsOneWidget);
    expect(find.text('₹7,920'), findsOneWidget);
  });
}
