import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

const amount = 'Amount in rupees';

void main() {
  Future<void> start(WidgetTester t, String rupees, List<String> friends) async {
    await t.tapLabel('Add transaction');
    await t.fill(amount, rupees);
    await t.tapOn('Split with friends');
    for (final f in friends) {
      await t.tapOn(f);
    }
  }

  testWidgets('a bill I paid', (t) async {
    final d = await pumpApp(t);
    await start(t, '1000', ['Rahul', 'Priya']);
    expect(find.text('Your share is ₹333.34, and only that counts as spending. Priya and Rahul each owe you ₹333.33.'), findsOneWidget);
    await t.tapOn('Done');
    expect(find.text('With Priya and Rahul'), findsOneWidget);
    await t.tapOn('Save expense');
    expect(find.textContaining('Your share is ₹333.34'), findsOneWidget);
    final added = d.txs.where((x) => x.billWays == 3);
    expect((added.length, added.fold(0, (a, x) => a + x.paise)), (3, 100000));
    expect((t.balance(d, 'rahul'), t.balance(d, 'priya')), (93333, 8333));
    expect(spentIn(d.txs, '2026-12'), 1245000 + 33334);
  });

  testWidgets('a bill a friend paid', (t) async {
    final d = await pumpApp(t);
    await start(t, '900', ['Rahul', 'Kabir']);
    await t.tapOn(find.widgetWithText(OptionRow, 'Kabir'));
    expect(find.textContaining('You owe Kabir ₹300.'), findsOneWidget);
    await t.tapOn('Done');
    expect(find.text('With Kabir and Rahul. Kabir paid'), findsOneWidget);
    await t.tapOn('Save expense');
    expect((t.balance(d, 'kabir'), t.balance(d, 'rahul')), (60000, 60000));
    expect(spentIn(d.txs, '2026-12'), 1275000);
  });

  testWidgets('a new friend can join, and the split can be dropped', (t) async {
    final d = await pumpApp(t);
    await start(t, '600', ['Rahul']);
    await t.tapOn('Add someone new');
    await t.fill('Name', 'Anita');
    await t.tapOn(find.widgetWithText(PillButton, 'Add person'));
    expect(find.textContaining('Anita and Rahul each owe you ₹200.'), findsOneWidget);
    await t.tapOn('Do not split');
    expect(find.text('Share the bill equally'), findsOneWidget);
    await t.tapOn('Save expense');
    final x = newestFirst(d.txs).first;
    expect((x.paise, x.billWays, d.txs.length), (60000, null, 19));
  });

  testWidgets('changing to a loan drops the split', (t) async {
    final d = await pumpApp(t);
    await start(t, '500', ['Rahul']);
    await t.tapOn('Done');
    await t.tapOn('Money lent');
    await t.tapOn('Choose person');
    await t.tapOn('Priya');
    await t.tapOn('Save');
    expect((d.txs.length, t.balance(d, 'priya'), t.balance(d, 'rahul')), (19, 25000, 60000));
  });

  testWidgets('one share is edited on its own', (t) async {
    final d = await pumpApp(t);
    await start(t, '1000', ['Rahul', 'Priya']);
    await t.tapOn('Done');
    await t.tapOn('Save expense');
    await t.tapOn('₹333.34');
    expect(find.text('Split 3 ways'), findsOneWidget);
    expect(find.textContaining('Whole bill ₹1,000'), findsOneWidget);
    await t.tapOn('Edit');
    expect(find.text('Split with friends'), findsNothing);
    await t.fill('Note', 'Pizza');
    await t.tapOn('Save expense');
    expect(d.txs.where((x) => x.billWays == 3).length, 3);
    expect(d.txs.firstWhere((x) => x.note == 'Pizza').billPaise, 100000);
  });

  testWidgets('a tiny bill is refused', (t) async {
    final d = await pumpApp(t);
    await start(t, '0.02', ['Rahul', 'Priya']);
    await t.tapOn('Done');
    await t.tapOn('Save expense');
    expect(find.text('That amount is too small to split.'), findsOneWidget);
    expect(d.txs.length, 18);
  });

  testWidgets('friends with the same name can be told apart', (t) async {
    await pumpApp(
      t,
      people: const [
        Person(id: 'a', name: 'Rahul', phone: '98555 01001'),
        Person(id: 'b', name: 'Rahul'),
      ],
      txs: [],
    );
    await t.tapLabel('Add transaction');
    await t.tapOn('Split with friends');
    expect(find.text('Number ending 1001'), findsOneWidget);
    expect(find.text('No number'), findsOneWidget);
    await t.tapOn('Number ending 1001');
    expect(find.text('Number ending 1001'), findsNWidgets(2), reason: 'also under Who paid?');
  });
}
