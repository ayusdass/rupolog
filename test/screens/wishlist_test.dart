import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  testWidgets('shows the planned total without counting it as spending', (t) async {
    await pumpApp(t);
    expect(find.text('₹12,450'), findsOneWidget);
    await t.tab('Wishlist');
    for (final s in ['₹4,498', 'Not counted in your spending', 'Jeans', 'Backpack']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
  });

  testWidgets('adds, edits and removes an item', (t) async {
    final d = await pumpApp(t, wishes: []);
    await t.tab('Wishlist');
    await t.tapOn('Add item');
    await t.tapOn(find.widgetWithText(PillButton, 'Add item').last);
    expect(find.text('Enter what you want to buy.'), findsOneWidget);
    await t.fill('What do you want to buy?', 'Headphones');
    await t.fill('Price in rupees', 'x');
    expect(find.text('Only numbers are allowed.'), findsOneWidget);
    await t.tapOn(find.widgetWithText(PillButton, 'Add item').last);
    expect(find.text('Enter a price above ₹0.'), findsOneWidget);
    await t.fill('Price in rupees', '1,500.50');
    await t.tapOn(find.widgetWithText(PillButton, 'Add item').last);
    expect((d.wishes.single.name, d.wishes.single.paise), ('Headphones', 150050));
    await t.tapOn('Headphones');
    await t.fill('Price in rupees', '1400');
    await t.tapOn('Save changes');
    expect(d.wishes.single.paise, 140000);
    await t.tapOn('Headphones');
    await t.tapOn('Remove from list');
    expect(d.wishes, isEmpty);
    expect(d.txs.length, 18);
  });

  testWidgets('buying moves the item into spending only once saved', (t) async {
    final d = await pumpApp(t);
    await t.tab('Wishlist');
    await t.tapOn('Jeans');
    await t.tapOn('I bought it');
    expect(find.text('1999'), findsOneWidget);
    await t.tapLabel('Back');
    expect(d.wishes.length, 2);
    await t.tapOn('Jeans');
    await t.tapOn('I bought it');
    await t.fill('Amount in rupees', '1800');
    await t.tapOn('Save expense');
    expect([for (final w in d.wishes) w.name], ['Backpack']);
    final x = newestFirst(d.txs).first;
    expect((x.type, x.paise, x.note), (TxType.personal, 180000, 'Jeans'));
    expect(spentIn(d.txs, '2026-12'), 1425000);
  });

  testWidgets('buying uses a price just typed', (t) async {
    await pumpApp(t);
    await t.tab('Wishlist');
    await t.tapOn('Jeans');
    await t.fill('Price in rupees', '1800');
    await t.tapOn('I bought it');
    expect(find.text('1800'), findsOneWidget);
  });

  testWidgets('items are listed by name', (t) async {
    await pumpApp(t);
    await t.tab('Wishlist');
    expect(t.getTopLeft(find.text('Backpack')).dy, lessThan(t.getTopLeft(find.text('Jeans')).dy));
  });

  testWidgets('the Saved message does not cover Add item', (t) async {
    await pumpApp(t);
    await t.tab('Wishlist');
    await t.tapOn('Jeans');
    await t.tapOn('I bought it');
    await t.tapOn('Save expense');
    expect(t.getRect(find.text('Saved')).overlaps(t.getRect(find.widgetWithText(PillButton, 'Add item'))), isFalse);
    expect(find.text('Add item').hitTestable(), findsOneWidget);
  });
}
