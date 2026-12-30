import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/screens/wishlist.dart';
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

  testWidgets('an item can have a link, which opens and can be removed', (t) async {
    final phone = FakeDevice(), d = await pumpApp(t, wishes: [], device: phone);
    await t.tab('Wishlist');
    await t.tapOn('Add item');
    await t.fill('What do you want to buy?', 'Trousers');
    await t.fill('Price in rupees', '1200');
    await t.fill('Link', 'not a link');
    await t.tapOn(find.widgetWithText(PillButton, 'Add item').last);
    expect(find.text('Enter a web link, like https://shop.com/item.'), findsOneWidget);
    expect(d.wishes, isEmpty);
    await t.fill('Link', 'Look at this! https://www.shop.example/p/1?x=2');
    await t.tapOn(find.widgetWithText(PillButton, 'Add item').last);
    expect(d.wishes.single.link, 'https://www.shop.example/p/1?x=2');
    expect(find.text('shop.example'), findsOneWidget);
    await t.tapOn('Trousers');
    await t.tapOn('Open link');
    expect(phone.links, ['https://www.shop.example/p/1?x=2']);
    // Changing the price keeps the link; clearing it removes it.
    await t.fill('Price in rupees', '1100');
    await t.tapOn('Save changes');
    expect((d.wishes.single.paise, d.wishes.single.link), (110000, 'https://www.shop.example/p/1?x=2'));
    await t.tapOn('Trousers');
    await t.fill('Link', '');
    await t.tapOn('Save changes');
    expect(d.wishes.single.link, '');
    await t.tapOn('Trousers');
    expect(find.text('Open link'), findsNothing);
  });

  testWidgets('says when a link cannot be opened', (t) async {
    final phone = FakeDevice()..linkFails = true;
    await pumpApp(
      t,
      wishes: const [Wish(id: 'w', name: 'Trousers', paise: 100, link: 'https://shop.example')],
      device: phone,
    );
    await t.tab('Wishlist');
    await t.tapOn('Trousers');
    await t.tapOn('Open link');
    expect(find.text('That link could not be opened.'), findsOneWidget);
  });

  test('understands links as people paste them', () {
    expect(webLink(''), '');
    expect(webLink('  '), '');
    expect(webLink('shop.example/p/1'), 'https://shop.example/p/1');
    expect(webLink('HTTP://shop.example'), 'HTTP://shop.example');
    expect(webLink('Buy now https://shop.example/a.'), 'https://shop.example/a');
    for (final bad in [
      'trousers',
      'two words',
      'javascript:alert(1)',
      'file:///etc/x',
      'upi://pay?pa=a@b',
      'https://',
      'me@bank.com',
      'https://shop.example/${'a' * 2000}',
    ]) {
      expect(webLink(bad), null, reason: bad);
    }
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

  testWidgets('each item has a filled heart in its own colour', (t) async {
    await pumpApp(t);
    await t.tab('Wishlist');
    final hearts = t.widgetList<SoftCircle>(find.byType(SoftCircle)).toList();
    expect({for (final h in hearts) h.tint}, hasLength(2));
    for (final h in hearts) {
      final icon = h.child as AppIcon;
      expect((icon.name, icon.color), ('love', h.tint.color));
    }
  });
}
