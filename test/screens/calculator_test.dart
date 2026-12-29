import 'package:expensetracker/look.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  Future<void> keys(WidgetTester t, String s) async {
    for (final k in s.split('')) {
      await t.tap(find.byKey(ValueKey('calc$k')));
      await t.pump();
    }
    await t.pumpAndSettle();
  }

  Future<void> open(WidgetTester t, {String? from}) async {
    await pumpApp(t);
    await t.tapLabel('Add transaction');
    if (from != null) await t.fill('Amount in rupees', from);
    await t.tapLabel('Open calculator');
  }

  String typed(WidgetTester t) => t
      .widget<EditableText>(find.descendant(of: find.bySemanticsLabel(RegExp('^Amount in rupees')), matching: find.byType(EditableText)).first)
      .controller
      .text;

  testWidgets('adds several items and fills the amount', (t) async {
    await open(t);
    await keys(t, '120+45.50+80');
    expect(find.text('₹245.50'), findsOneWidget);
    await t.tapOn('Use ₹245.50');
    expect(typed(t), '245.50');
  });

  testWidgets('continues from the amount, and = starts a new number', (t) async {
    await open(t, from: '100');
    await keys(t, '+20');
    expect(find.text('₹120'), findsOneWidget);
    await keys(t, '=5');
    expect(find.text('₹5'), findsOneWidget);
  });

  testWidgets('dividing by zero cannot be used', (t) async {
    await open(t);
    await keys(t, '5/0');
    expect(find.text('You cannot divide by zero.'), findsOneWidget);
    expect(t.widget<PillButton>(find.widgetWithText(PillButton, 'Use total')).onTap, isNull);
  });

  testWidgets('a total below zero cannot be used', (t) async {
    await open(t);
    await keys(t, '5-9');
    expect(find.text('The total must be above ₹0.'), findsOneWidget);
  });

  testWidgets('clear, delete last, repeated signs and points', (t) async {
    await open(t);
    await keys(t, '+*5+*2');
    expect(find.text('5 × 2'), findsOneWidget);
    await keys(t, 'C1.2.3');
    expect(find.text('₹1.23'), findsOneWidget);
    await keys(t, '<');
    expect(find.text('₹1.20'), findsOneWidget);
    await keys(t, 'C007');
    expect(find.text('₹7'), findsOneWidget);
  });

  testWidgets('cancel keeps the earlier amount', (t) async {
    await open(t, from: '100');
    await keys(t, '+20');
    await t.tapOn('Cancel');
    expect(typed(t), '100');
  });

  testWidgets('= on a total below zero keeps the sum going', (t) async {
    await open(t);
    await keys(t, '5-9=0');
    expect(find.text('5 − 90'), findsOneWidget);
  });
}
