import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/screens/common.dart';
import 'package:expensetracker/screens/expenses.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../harness.dart';

const amount = 'Amount in rupees';

void main() {
  testWidgets('the month is broken down by category, largest first', (t) async {
    await pumpApp(t);
    await t.tapOn('Personal');
    final bars = t.widgetList<CategoryBar>(find.byType(CategoryBar)).toList();
    expect([for (final b in bars) b.name], ['Shopping', 'Gifts', 'Bills', 'Groceries', 'Fun', 'Food', 'Health', 'Travel']);
    expect(find.descendant(of: find.byType(CategoryBar).first, matching: find.text('26%')), findsOneWidget);
    expect(bars.first.paise, 320000);
    await t.tapOn('Dec');
    await t.tapOn('Nov');
    expect([for (final b in t.widgetList<CategoryBar>(find.byType(CategoryBar))) b.name], ['Travel', 'Groceries', 'Bills']);
  });

  testWidgets('a purchase gets the chosen category', (t) async {
    final d = await pumpApp(t);
    await t.add();
    await t.fill(amount, '100');
    await t.tapOn('Category');
    await t.tapOn('Food');
    await t.tapOn('Save expense');
    expect(newestFirst(d.txs).first.category, 'Food');
    await t.tapOn('−₹100');
    await t.tapOn('Edit');
    await t.tapOn('Category');
    await t.tapOn('Fun');
    await t.tapOn('Save expense');
    expect(newestFirst(d.txs).first.category, 'Fun');
    expect(find.text('Fun'), findsOneWidget);
  });

  testWidgets('lending has no category, and a wish starts as Shopping', (t) async {
    final d = await pumpApp(t);
    await t.add();
    await t.tapOn('Gave loan');
    expect(find.text('Category'), findsNothing);
    await t.tapLabel('Back');
    await t.tapOn('Leave');
    await t.tab('Wishlist');
    await t.tapOn('Jeans');
    await t.tapOn('I bought it');
    await t.tapOn('Save expense');
    expect(newestFirst(d.txs).first.category, 'Shopping');
  });

  testWidgets('the budget says what remains, and warns in red when over', (t) async {
    await pumpApp(t, budget: 1500000);
    final left = t.widget<Text>(find.text('₹2,550 remaining'));
    expect(left.style!.fontWeight, FontWeight.w400, reason: 'small and quiet');
    await t.add();
    await t.fill(amount, '2600');
    await t.tapOn('Save expense');
    expect(find.textContaining('You are now over this month’s budget'), findsOneWidget);
    final over = find.text('Over your ₹15,000 budget by ₹50');
    expect(over, findsOneWidget);
    expect(t.widget<Text>(over).style!.color, red);
    await t.tapOn('Dec');
    await t.tapOn('Nov');
    expect(find.byType(BudgetLine), findsNothing);
  });

  testWidgets('a budget can be set, changed and removed', (t) async {
    final d = await pumpApp(t);
    expect(find.textContaining('remaining'), findsNothing);
    await t.tapOn('Personal');
    await t.tapOn('Monthly budget');
    await t.tapOn('Save budget');
    expect(find.text('Enter a budget above ₹0.'), findsOneWidget);
    await t.fill('Most you want to spend in a month', '20000');
    await t.tapOn('Save budget');
    expect(d.budget, 2000000);
    expect(find.text('₹7,550 remaining'), findsOneWidget);
    await t.tapOn('Monthly budget');
    await t.tapOn('Remove budget');
    expect(d.budget, 0);
    expect(find.textContaining('remaining'), findsNothing);
  });

  testWidgets('the slider sets the budget in steps of 500, and follows what is typed', (t) async {
    final d = await pumpApp(t);
    await t.tapOn('Personal');
    await t.tapOn('Monthly budget');
    final slider = find.byType(Slider);
    double at() => t.widget<Slider>(slider).value;
    String typed() => t.widget<EditableText>(find.byType(EditableText)).controller.text;
    expect(at(), 0);
    await t.drag(slider, const Offset(-20, 0)); // takes hold in the middle
    await t.pumpAndSettle();
    expect(at() % 500, 0);
    expect(at(), greaterThan(0));
    expect(typed(), '${at().round()}');
    await t.fill('Most you want', '7250');
    expect(at(), 7000 + 500, reason: 'the nearest step');
    expect(typed(), '7250', reason: 'an exact amount is kept');
    await t.tapOn('Save budget');
    expect(d.budget, 725000);
  });

  testWidgets('a budget above the slider is kept', (t) async {
    final d = await pumpApp(t, budget: 12000000);
    await t.tapOn('Personal');
    await t.tapOn('Monthly budget');
    expect(t.takeException(), isNull);
    expect(t.widget<Slider>(find.byType(Slider)).value, 50000);
    await t.tapOn('Save budget');
    expect(d.budget, 12000000);
  });
}
