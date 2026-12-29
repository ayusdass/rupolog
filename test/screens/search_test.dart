import 'package:expensetracker/screens/common.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  const box = 'Search transactions';
  int rows(WidgetTester t) => t.widgetList(find.byType(TxRow, skipOffstage: false)).length;

  testWidgets('finds by name, type, amount and date', (t) async {
    await pumpApp(t);
    await t.tab('Activity');
    for (final (q, n) in [('rahul', 2), ('rahul repayment', 1), ('₹2,450', 1), ('2450', 1), ('26 dec', 1), ('groceries', 2)]) {
      await t.fill(box, q);
      expect(rows(t), n, reason: q);
      expect(find.text('$n found'), findsOneWidget, reason: q);
    }
    await t.fill(box, 'zzz');
    expect(find.text('Nothing found'), findsOneWidget);
    expect(rows(t), 0);
  });

  testWidgets('the search stays after opening a result, and clears with the tab', (t) async {
    await pumpApp(t);
    await t.tab('Activity');
    await t.fill(box, 'book');
    await t.tapOn('Book Nook');
    await t.tapLabel('Back');
    expect(find.text('1 found'), findsOneWidget);
    await t.tab('Home');
    await t.tab('Activity');
    expect(find.textContaining('found'), findsNothing);
  });

  testWidgets('there is nothing to search in a new account', (t) async {
    await pumpApp(t, txs: [], people: [], wishes: []);
    await t.tab('Activity');
    expect(find.bySemanticsLabel(box), findsNothing);
  });
}
