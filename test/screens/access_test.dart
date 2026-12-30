import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

/// What Android asks of every app: targets large enough to press, a name for
/// each of them, and text that stands out from what is behind it.
void main() {
  Future<void> check(WidgetTester t, String where) async {
    await expectLater(t, meetsGuideline(androidTapTargetGuideline), reason: '$where: size');
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline), reason: '$where: names');
    await expectLater(t, meetsGuideline(textContrastGuideline), reason: '$where: contrast');
  }

  testWidgets('the four tabs', (t) async {
    final handle = t.ensureSemantics();
    await pumpApp(t, budget: 1500000);
    await check(t, 'Home');
    for (final tab in ['Activity', 'People', 'Wishlist']) {
      await t.tapOn(tab);
      await check(t, tab);
    }
    handle.dispose();
  });

  testWidgets('signing in', (t) async {
    final handle = t.ensureSemantics();
    await startGuest(t, web: true);
    await t.tapOn('Sign in to see your records');
    await check(t, 'the sign-in panel');
    handle.dispose();
  });

  testWidgets('the desktop layout', (t) async {
    final handle = t.ensureSemantics();
    await pumpApp(t, size: const Size(1280, 800), budget: 1500000);
    await check(t, 'Home');
    handle.dispose();
  });

  testWidgets('pages and panels', (t) async {
    final handle = t.ensureSemantics();
    await pumpApp(t, budget: 1500000);
    await t.tapOn('Personal');
    await check(t, 'Personal');
    await t.tapLabel('Back');
    await t.tapLabel('Add transaction');
    await check(t, 'the + panel');
    await t.tapOn('Expense');
    await check(t, 'the form');
    await t.tapLabel('Back');
    await t.tapLabel('Account and settings');
    await check(t, 'Account');
    await t.tapOn('FAQs');
    await check(t, 'FAQs');
    await t.tapLabel('Back');
    await t.tapLabel('Back');
    await t.tab('People');
    await t.tapOn('Rahul');
    await check(t, 'a person');
    await t.tapOn('Remind');
    await check(t, 'the reminder');
    handle.dispose();
  });
}
