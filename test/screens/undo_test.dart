import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/screens/common.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  /// Everything that is kept about the transactions, to compare before and after.
  Set<String> all(Iterable<Tx> txs) => {
    for (final t in txs)
      '${t.id} ${t.type} ${t.paise} ${t.date} ${t.personId} ${t.merchant} ${t.note} ${t.category} ${t.createdAt} ${t.billPaise} ${t.billWays} '
          '${t.subscriptionId} ${t.imported} ${t.reference}',
  };

  Future<void> undo(WidgetTester t) async {
    await t.tapOn('Undo');
    expect(find.text('Undone'), findsOneWidget);
  }

  for (final inset in [0.0, 34.0]) {
    testWidgets('a new transaction can be undone, from just above the dock, $inset', (t) async {
      final data = await pumpApp(t), before = all(data.txs);
      t.view.padding = t.view.viewPadding = FakeViewPadding(bottom: inset); // for the phone's own gesture bar
      await t.pumpAndSettle();
      await t.add();
      await t.fill('Amount in rupees', '120');
      await t.tapOn('Save expense');
      expect(data.txs.length, before.length + 1);
      final bar = t.getRect(find.ancestor(of: find.text('Undo'), matching: find.byType(ToastCard))), dock = t.getRect(find.byType(Dock));
      expect(bar.bottom, lessThan(dock.top));
      expect(dock.top - bar.bottom, lessThan(40));
      await undo(t);
      expect(t.getRect(find.byType(ToastCard)).bottom, closeTo(bar.bottom, 1), reason: 'in the same place');
      expect(all(data.txs), before);
    });
  }

  testWidgets('a change and a deletion can be undone', (t) async {
    final data = await pumpApp(t), before = all(data.txs);
    Future<void> open() async {
      await t.tapOn('Book Nook');
      await t.tapLabel('Edit transaction');
    }

    await open();
    await t.fill('Amount in rupees', '5');
    await t.tapOn('Save expense');
    expect(all(data.txs), isNot(before));
    await undo(t);
    expect(all(data.txs), before);
    await t.tapLabel('Back');
    await open();
    await t.tapOn('Delete');
    await t.tapOn('Delete'); // and yes, really
    expect(data.txs.length, before.length - 1);
    await undo(t);
    expect(all(data.txs), before);
    expect(find.widgetWithText(TxRow, 'Book Nook'), findsOneWidget);
  });

  testWidgets('undoing a split takes back every share', (t) async {
    final data = await pumpApp(t), before = all(data.txs);
    await t.add();
    await t.fill('Amount in rupees', '300');
    await t.tapOn('Split with friends');
    await t.tapOn(find.text('Kabir').last);
    await t.tapOn(find.text('Neha').last);
    await t.tapOn('Done');
    await t.tapOn('Save expense');
    expect(data.txs.length, before.length + 3);
    await undo(t);
    expect(all(data.txs), before);
  });

  testWidgets('undoing a bought wish puts it back on the list', (t) async {
    final data = await pumpApp(t), before = all(data.txs), wishes = {for (final w in data.wishes) '${w.id} ${w.name} ${w.paise} ${w.link}'};
    await t.tab('Wishlist');
    await t.tapOn('Backpack');
    await t.tapOn('I bought it');
    await t.tapOn('Save expense');
    expect(data.wishes.length, wishes.length - 1);
    await undo(t);
    expect(all(data.txs), before);
    expect({for (final w in data.wishes) '${w.id} ${w.name} ${w.paise} ${w.link}'}, wishes);
  });

  testWidgets('the bar can be swiped to either side, which keeps what was saved', (t) async {
    final data = await pumpApp(t), before = data.txs.length;
    final ways = <Future<void> Function()>[
      () => t.fling(find.byType(ToastCard), const Offset(300, 0), 1000),
      () => t.fling(find.byType(ToastCard), const Offset(-300, 0), 1000),
    ];
    for (final (i, dismiss) in ways.indexed) {
      await t.add();
      await t.fill('Amount in rupees', '120');
      await t.tapOn('Save expense');
      expect(find.byType(ToastCard), findsOneWidget);
      await dismiss();
      await t.pumpAndSettle();
      expect(find.byType(ToastCard), findsNothing);
      expect(find.text('Overview').hitTestable(), findsOneWidget, reason: 'the page does not turn');
      expect(data.txs.length, before + i + 1);
    }
  });

  testWidgets('wishes: adding, changing and removing can be undone', (t) async {
    final data = await pumpApp(t);
    Set<String> wishes() => {for (final w in data.wishes) '${w.id} ${w.name} ${w.paise} ${w.link}'};
    final before = wishes();
    await t.tab('Wishlist');
    await t.tapOn('Add item');
    await t.fill('What do you want to buy?', 'Lamp');
    await t.fill('Price in rupees', '900');
    await t.tapOn(find.text('Add item').last);
    expect(data.wishes.length, before.length + 1);
    final bar = t.getRect(find.byType(ToastCard));
    expect(bar.overlaps(t.getRect(find.widgetWithText(PillButton, 'Add item'))), isFalse);
    await undo(t);
    expect(wishes(), before);
    await t.tapOn('Backpack');
    await t.fill('Price in rupees', '1');
    await t.tapOn('Save changes');
    expect(wishes(), isNot(before));
    await undo(t);
    expect(wishes(), before);
    await t.tapOn('Backpack');
    await t.tapOn('Remove from list');
    expect(data.wishes.length, before.length - 1);
    await undo(t);
    expect(wishes(), before);
  });

  testWidgets('subscriptions: undoing also takes back the payment added for today', (t) async {
    const rent = Subscription(id: 's', name: 'Rent', paise: 500000, next: '2027-01-05', day: 5, category: 'Bills');
    final data = await pumpApp(t, subscriptions: [rent]);
    Set<String> subscriptions() => {for (final s in data.subscriptions) '${s.id} ${s.name} ${s.paise} ${s.next} ${s.day} ${s.category}'};
    final before = subscriptions(), txs = all(data.txs);
    await t.tapOn('Personal');
    await t.tapOn('Subscriptions');
    await t.tapOn('Add subscription');
    await t.fill('Name', 'Recharge');
    await t.fill('Amount each month in rupees', '299');
    await t.tapOn(find.text('Add subscription').last);
    expect((data.subscriptions.length, data.txs.length), (2, txs.length + 1), reason: 'due today');
    await undo(t);
    expect(subscriptions(), before);
    expect(all(data.txs), txs);
    await t.tapOn('Rent');
    await t.fill('Amount each month in rupees', '1');
    await t.tapOn('Save changes');
    expect(subscriptions(), isNot(before));
    await undo(t);
    expect(subscriptions(), before);
    await t.tapOn('Rent');
    await t.tapOn('Remove');
    expect(data.subscriptions, isEmpty);
    await undo(t);
    expect(subscriptions(), before);
    expect(all(data.txs), txs);
  });

  testWidgets('the bar can be swiped away after removing a wish or a subscription too', (t) async {
    const rent = Subscription(id: 's', name: 'Rent', paise: 500000, next: '2027-01-05', day: 5, category: 'Bills');
    final data = await pumpApp(t, subscriptions: [rent]), wishes = data.wishes.length;
    Future<void> swipeAway(double dx) async {
      expect(find.text('Undo'), findsOneWidget);
      await t.fling(find.byType(ToastCard), Offset(dx, 0), 1000);
      await t.pumpAndSettle();
      expect(find.byType(ToastCard), findsNothing);
    }

    await t.tab('Wishlist');
    await t.tapOn('Backpack');
    await t.tapOn('Remove from list');
    await swipeAway(-300);
    expect(data.wishes.length, wishes - 1);
    expect(find.text('Planned to buy').hitTestable(), findsOneWidget, reason: 'the page does not turn');
    await t.tab('Home');
    await t.tapOn('Personal');
    await t.tapOn('Subscriptions');
    await t.tapOn('Rent');
    await t.tapOn('Remove');
    await swipeAway(300);
    expect(data.subscriptions, isEmpty);
  });

  testWidgets('a screen reader hears the message and the Undo button apart', (t) async {
    final handle = t.ensureSemantics();
    await pumpApp(t);
    await t.add();
    await t.fill('Amount in rupees', '120');
    await t.tapOn('Save expense');
    expect(find.bySemanticsLabel('Saved'), findsOneWidget);
    expect(t.getSemantics(find.bySemanticsLabel('Undo')), isSemantics(label: 'Undo', isButton: true, hasTapAction: true));
    handle.dispose();
  });

  testWidgets('other messages have no Undo', (t) async {
    await pumpApp(t);
    await t.tab('People');
    await t.tapOn('Kabir');
    await t.tapOn('Call');
    expect(find.text('Undo'), findsNothing);
  });
}
