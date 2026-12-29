import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/screens/common.dart';
import 'package:expensetracker/screens/expenses.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

const amount = 'Amount in rupees';

void main() {
  testWidgets('the month is broken down by category, largest first', (t) async {
    await pumpApp(t);
    await t.tapOn('Personal expenses');
    final bars = t.widgetList<CategoryBar>(find.byType(CategoryBar)).toList();
    expect([for (final b in bars) b.name], ['Shopping', 'Gifts', 'Bills', 'Groceries', 'Fun', 'Food', 'Health', 'Travel']);
    expect(find.descendant(of: find.byType(CategoryBar).first, matching: find.text('26%')), findsOneWidget);
    expect(bars.first.paise, 320000);
    await t.tapOn('Spent this month');
    await t.tapOn('Nov');
    expect([for (final b in t.widgetList<CategoryBar>(find.byType(CategoryBar))) b.name], ['Travel', 'Groceries', 'Bills']);
  });

  testWidgets('a purchase gets the chosen category', (t) async {
    final d = await pumpApp(t);
    await t.tapLabel('Add transaction');
    await t.fill(amount, '100');
    await t.tapOn('Category');
    await t.tapOn('Food');
    await t.tapOn('Save expense');
    expect(newestFirst(d.txs).first.category, 'Food');
    await t.tapOn('₹100');
    await t.tapOn('Edit');
    await t.tapOn('Category');
    await t.tapOn('Fun');
    await t.tapOn('Save expense');
    expect(newestFirst(d.txs).first.category, 'Fun');
    expect(find.text('Fun'), findsOneWidget);
  });

  testWidgets('lending has no category, and a wish starts as Shopping', (t) async {
    final d = await pumpApp(t);
    await t.tapLabel('Add transaction');
    await t.tapOn('Money lent');
    expect(find.text('Category'), findsNothing);
    await t.tapLabel('Back');
    await t.tapOn('Leave');
    await t.tab('Wishlist');
    await t.tapOn('Jeans');
    await t.tapOn('I bought it');
    await t.tapOn('Save expense');
    expect(newestFirst(d.txs).first.category, 'Shopping');
  });

  testWidgets('the budget warns when close, and in red when over', (t) async {
    await pumpApp(t, budget: 1500000);
    expect(find.text('Close to budget: ₹2,550 left of ₹15,000'), findsOneWidget);
    await t.tapLabel('Add transaction');
    await t.fill(amount, '2600');
    await t.tapOn('Save expense');
    expect(find.textContaining('You are now over this month’s budget'), findsOneWidget);
    final over = find.text('Over your ₹15,000 budget by ₹50');
    expect(over, findsOneWidget);
    expect(t.widget<Text>(over).style!.color, red);
    await t.tapOn('Spent this month');
    await t.tapOn('Nov');
    expect(find.byType(BudgetLine), findsNothing);
  });

  testWidgets('a budget can be set, changed and removed', (t) async {
    final d = await pumpApp(t);
    expect(find.textContaining('left of'), findsNothing);
    await t.tapOn('Personal expenses');
    await t.tapOn('Monthly budget');
    await t.tapOn('Save budget');
    expect(find.text('Enter a budget above ₹0.'), findsOneWidget);
    await t.fill('Most you want to spend in a month', '20000');
    await t.tapOn('Save budget');
    expect(d.budget, 2000000);
    expect(find.text('₹7,550 left of ₹20,000'), findsOneWidget);
    await t.tapOn('Monthly budget');
    await t.tapOn('Remove budget');
    expect(d.budget, 0);
    expect(find.textContaining('left of'), findsNothing);
  });
}
