import 'package:expensetracker/look.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  /// Every amount now on screen or read aloud.
  List<String> amounts(WidgetTester t) => [
    for (final w in t.widgetList<Text>(find.byType(Text).hitTestable()))
      if (RegExp(r'₹\d').hasMatch(w.data ?? '')) w.data!,
  ];

  testWidgets('the eye hides amounts on every page, and is remembered', (t) async {
    final phone = FakeDevice();
    await pumpApp(t, device: phone, budget: 1500000);
    expect(amounts(t), isNotEmpty);
    await t.tapLabel('Hide amounts');
    expect(phone.amountsHidden, isTrue);
    expect(amounts(t), isEmpty);
    expect(find.text('₹••••'), findsWidgets);
    expect(find.semantics.byLabel(RegExp(r'₹\d')).evaluate(), isEmpty);
    for (final tab in ['Activity', 'People', 'Wishlist']) {
      await t.tab(tab);
      expect(amounts(t), isEmpty, reason: tab);
    }
    await t.tab('People');
    await t.tapOn('Rahul');
    expect(amounts(t), isEmpty, reason: 'a person');
    await t.tapLabel('Back');
    await t.tab('Home');
    await t.tapOn('Personal');
    expect(amounts(t), isEmpty, reason: 'Personal');
    await t.tapOn('Subscriptions');
    expect(amounts(t), isEmpty, reason: 'Subscriptions');
    await t.tapLabel('Back');
    await t.tapLabel('Show amounts');
    expect(phone.amountsHidden, isFalse);
    expect(amounts(t), isNotEmpty);
  });

  testWidgets('starts hidden if it was left hidden', (t) async {
    await pumpApp(t, device: FakeDevice()..amountsHidden = true);
    expect(amounts(t), isEmpty);
    expect(find.bySemanticsLabel('Show amounts'), findsOneWidget);
  });

  testWidgets('what you type yourself stays visible', (t) async {
    await pumpApp(t, device: FakeDevice()..amountsHidden = true);
    await t.add();
    await t.fill('Amount in rupees', '321');
    expect(find.text('321'), findsOneWidget);
  });

  test('hides the whole amount and its sign', () {
    expect(withoutAmounts('Close to budget: ₹2,550.50 left of ₹15,000'), 'Close to budget: ₹•••• left of ₹••••');
    expect(withoutAmounts('+₹1,500'), '₹••••');
    expect(withoutAmounts('−₹250'), '₹••••');
    expect(withoutAmounts('26 Dec'), '26 Dec');
  });
}
