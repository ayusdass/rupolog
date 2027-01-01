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
    for (final s in ['Monthly Spending', 'Dec', '₹12,450', '+₹1,500', '−₹250', 'Recent transactions']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(rows(t), ['Book Nook', 'Corner Cafe', 'Star Cinema', 'Green Basket', 'Rahul']);
    expect(find.text('Got back · 10 Dec'), findsOneWidget);
  });

  testWidgets('choosing a month changes spending only', (t) async {
    await pumpApp(t);
    await t.tapOn('Dec');
    await t.tapOn('Nov');
    for (final s in ['Nov', '₹7,920', '+₹1,500', '−₹250']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(rows(t).first, 'Book Nook');
    await t.tapOn('Personal');
    expect(rows(t), ['Train tickets', 'Green Basket', 'Electricity bill']);
    expect(find.text('Add purchase'), findsOneWidget);
  });

  testWidgets('See all opens the full history by month', (t) async {
    final d = await pumpApp(t);
    await t.tapOn('See all');
    expect(find.text('Dec'), findsOneWidget);
    await t.scrollUntilVisible(find.text('−₹1,980'), 300, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).first);
    expect(find.text('Nov'), findsOneWidget);
    expect(d.txs.length, 18);
  });

  testWidgets('a row opens its transaction', (t) async {
    await pumpApp(t);
    await t.tapOn('Rahul');
    for (final s in ['Received from Rahul', '+₹400', '10 Dec', 'Got back', 'Edit']) {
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
    expect(find.text('Add someone you give money to or take money from.'), findsOneWidget);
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
    await t.tapOn('Personal');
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
    await t.add();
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
    expect(find.text('Jan'), findsOneWidget);
    expect(find.text('₹0'), findsOneWidget);
    expect(find.text('+₹1,500'), findsOneWidget);
  });

  testWidgets('a month the user chose is kept', (t) async {
    var now = '2026-12-31';
    await pumpApp(t, today: () => now);
    await t.tapOn('Dec');
    await t.tapOn('Nov');
    now = '2027-01-01';
    await leaveAndReturn(t);
    expect(find.text('Nov 2026'), findsOneWidget);
    expect(find.text('₹7,920'), findsOneWidget);
  });

  testWidgets('a swipe moves between the four pages, and the dock follows', (t) async {
    await pumpApp(t);
    Future<void> swipe(double dx) async {
      await t.fling(find.byType(PageView), Offset(dx, 0), 1200);
      await t.pumpAndSettle();
    }

    int tab() => t.widget<Dock>(find.byType(Dock)).index;
    for (final (i, title) in ['Overview', 'Activity', 'People', 'Wishlist'].indexed) {
      expect(tab(), i);
      expect(find.descendant(of: find.byType(PageView), matching: find.text(title)).hitTestable(), findsOneWidget);
      await swipe(-300);
    }
    expect(tab(), 3, reason: 'there is nothing after Wishlist');
    await swipe(300);
    expect(tab(), 2);
    await t.tab('Home');
    expect(tab(), 0);
    expect(find.text('Overview').hitTestable(), findsOneWidget);
    await t.tab('Wishlist');
    expect(find.text('Planned to buy').hitTestable(), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(tab(), 0, reason: 'back goes Home first');
  });

  testWidgets('swiping away from a search hides the keyboard, and scrolling is not a swipe', (t) async {
    await pumpApp(t);
    await t.tab('Activity');
    await t.fill('Search transactions', 'rahul');
    expect(t.testTextInput.isVisible, isTrue);
    await t.fling(find.byType(PageView), const Offset(-300, 0), 1200);
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isFalse);
    await t.fling(find.byType(PageView), const Offset(20, -300), 1200);
    await t.pumpAndSettle();
    expect(t.widget<Dock>(find.byType(Dock)).index, 2);
  });

  testWidgets('the glass highlight in the dock follows the finger', (t) async {
    await pumpApp(t);
    double left() => t.getRect(find.byKey(const ValueKey('dock glass'))).left;
    final home = left();
    final finger = await t.startGesture(const Offset(300, 400));
    await finger.moveBy(const Offset(-30, 0));
    await finger.moveBy(const Offset(-150, 0));
    await t.pump();
    final halfway = left();
    expect(halfway, greaterThan(home));
    await finger.up();
    await t.pumpAndSettle();
    await t.tab('Activity');
    expect(left(), greaterThan(halfway));
    // Letting go early glides back.
    await t.tab('Home');
    expect(left(), closeTo(home, .5));
  });

  testWidgets('a line in its own font closes the Home page', (t) async {
    await pumpApp(t);
    final line = find.text('Every rupee counts,\nso count every rupee.');
    expect(t.widget<Text>(line).style!.fontFamily, 'Dancing Script');
    expect(t.getTopLeft(line).dy, greaterThan(t.getTopLeft(find.text('Recent transactions')).dy));
  });

  testWidgets('a finger sliding along the dock moves the pages', (t) async {
    await pumpApp(t);
    int tab() => t.widget<Dock>(find.byType(Dock)).index;
    Offset at(String name) => t.getCenter(find.descendant(of: find.byType(Dock), matching: find.text(name)));
    final step = at('Activity') - at('Home');
    // Slowly to People and a little short of it: it settles there.
    final finger = await t.startGesture(at('Home'));
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(step * .1);
      await t.pump(const Duration(milliseconds: 30));
    }
    await t.pump(const Duration(milliseconds: 300));
    await finger.up();
    await t.pumpAndSettle();
    expect(tab(), 2);
    expect(find.text('Rahul').hitTestable(), findsOneWidget);
    // Past the end, and back past the start.
    await t.drag(find.byType(Dock), step * 5, warnIfMissed: false);
    await t.pumpAndSettle();
    expect(tab(), 3);
    await t.dragFrom(at('Wishlist'), -step * 6);
    await t.pumpAndSettle();
    expect(tab(), 0);
    // A tap still works.
    await t.tab('Activity');
    expect(tab(), 1);
  });

  testWidgets('the overview card names the month and shows the trend', (t) async {
    await pumpApp(t);
    expect(find.text('Monthly Spending'), findsOneWidget);
    expect(find.text('Dec'), findsOneWidget);
    // By 29 December: 12,450 against 7,920 in November.
    final amount = t.getRect(find.text('₹12,450')), trend = t.getRect(find.text('↑ 57%'));
    expect(trend.left, greaterThan(amount.right), reason: 'beside the amount');
    expect(trend.top, inInclusiveRange(amount.top - 4, amount.bottom));
    expect(find.text('vs last month'), findsOneWidget);
    await t.tapOn('Dec');
    await t.tapOn('Nov');
    expect(find.text('Nov'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing, reason: 'there is no October');
  });

  testWidgets('a new user chooses from this month only, and older ones join with what is in them', (t) async {
    Tx on(String id, String date) => Tx(id: id, type: TxType.personal, paise: 100, date: date, createdAt: 1);
    for (final (txs, months) in [
      (<Tx>[], ['Jan']),
      ([on('a', '2026-11-30'), on('b', '2027-01-02')], ['Jan', 'Nov 2026']),
    ]) {
      await t.pumpWidget(const SizedBox());
      await pumpApp(t, txs: txs, people: [], today: () => '2027-01-05');
      await t.tapOn('Jan');
      expect([for (final o in t.widgetList<OptionRow>(find.byType(OptionRow))) o.label], months);
    }
  });

  testWidgets('each kind of transaction has its own icon, colour and sign', (t) async {
    final looks = [for (final k in TxType.values) txLook(k)];
    expect([for (final l in looks) l.icon], ['bag', 'out', 'out', 'in', 'in']);
    expect({for (final l in looks) l.tint.back}, hasLength(5));
    await pumpApp(t);
    await t.tapOn('See all');
    for (final tx in [for (final e in t.widgetList<TxRow>(find.byType(TxRow))) e.tx]) {
      expect(moved(tx), startsWith(tx.type.incoming ? '+₹' : '−₹'));
      expect(find.descendant(of: find.byWidgetPredicate((w) => w is TxRow && w.tx.id == tx.id), matching: find.text(moved(tx))), findsOneWidget);
    }
  });

  testWidgets('the last row rests well clear of the bottom bar', (t) async {
    await pumpApp(t);
    await t.tapOn('See all');
    await t.drag(find.byType(TxRow).first, const Offset(0, -5000));
    await t.pumpAndSettle();
    final gap = t.getTopLeft(find.byType(Dock)).dy - t.getBottomLeft(find.byType(TxRow).last).dy;
    expect(gap, greaterThanOrEqualTo(40));
  });
}
