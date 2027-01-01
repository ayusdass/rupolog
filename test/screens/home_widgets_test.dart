import 'package:expensetracker/device.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/screens/entry_form.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  testWidgets('the widgets show this month and who owes whom, and follow every change', (t) async {
    final phone = FakeDevice();
    await pumpApp(t, device: phone, budget: 1500000);
    expect(phone.widgets, {
      'look': 'light',
      'month': 'December spending',
      'spent': '₹12,450',
      'left': '₹2,550 remaining',
      'part': 8300,
      'receive': '+₹1,500',
      'pay': '−₹250',
    });
    await t.add();
    await t.fill('Amount in rupees', '3000');
    await t.tapOn('Save expense');
    expect(phone.widgets, containsPair('spent', '₹15,450'));
    expect(phone.widgets, containsPair('left', '₹450 over your budget'));
    expect(phone.widgets, containsPair('part', 10000));
    await t.tapLabel('Account and settings');
    await t.tapOn('Dark');
    expect(phone.widgets, containsPair('look', 'dark'));
    await t.tapOn('Light');
  });

  final noAmount = predicate<Map<String, Object>>((m) => !m.values.any((v) => '$v'.contains(RegExp(r'₹\d'))) && m['part'] == -1, 'has no amount');

  testWidgets('no amount reaches them while amounts are hidden in the app', (t) async {
    final phone = FakeDevice();
    await pumpApp(t, device: phone, budget: 1500000);
    await t.tapLabel('Hide amounts');
    expect(phone.widgets, noAmount);
    expect(phone.widgets, containsPair('spent', '₹••••'));
    await t.tapLabel('Show amounts');
    expect(phone.widgets, containsPair('spent', '₹12,450'));
  });

  testWidgets('App Lock leaves them as they are, and a switch hides only theirs', (t) async {
    final phone = FakeDevice();
    AppLock lock() => AppLock(phone, const LockSetting(on: true));
    await pumpApp(t, device: phone, budget: 1500000, lock: lock());
    expect(phone.widgets, containsPair('spent', '₹12,450'));
    await t.tapLabel('Account and settings');
    final at = [
      for (final s in ['Privacy', 'App Lock', 'Hide amounts on widgets', 'Download my records']) t.getTopLeft(find.text(s)).dy,
    ];
    expect(at, [...at]..sort(), reason: 'it is under App Lock');
    await t.tapOn('Hide amounts on widgets');
    expect(phone.widgets, noAmount);
    await t.tapLabel('Back');
    expect(find.text('₹12,450'), findsOneWidget, reason: 'the app itself still shows them');
    await t.pumpWidget(const SizedBox());
    phone.widgets = null;
    await pumpApp(t, device: phone, budget: 1500000, lock: lock());
    expect(phone.widgets, noAmount, reason: 'it is remembered');
  });

  testWidgets('the website has no widgets to hide', (t) async {
    await pumpApp(t, device: FakeDevice()..inBrowser = true);
    await t.tapLabel('Account and settings');
    expect(find.text('Hide amounts on widgets'), findsNothing);
  });

  testWidgets('nothing of an account is left on them without one', (t) async {
    final (_, phone) = await startGuest(t);
    expect(phone.widgets, containsPair('spent', 'Sign in first'));
    expect(phone.widgets, containsPair('receive', '–'));
  });

  testWidgets('their buttons, and the shortcuts of the app icon, open the right form after App Lock', (t) async {
    for (final (asked, title) in [('out', 'Add expense'), ('in', 'Add money received'), ('any', 'What are you adding?')]) {
      await t.pumpWidget(const SizedBox());
      await pumpApp(t, device: FakeDevice()..asked = asked);
      expect(find.text(title), findsOneWidget, reason: asked);
    }
    for (final (asked, type) in [('out', TxType.personal), ('in', TxType.borrowed), ('lent', TxType.lent)]) {
      await t.pumpWidget(const SizedBox());
      final phone = FakeDevice()
        ..asked = asked
        ..auth = AuthResult.cancelled;
      await pumpApp(t, device: phone, lock: AppLock(phone, const LockSetting(on: true)));
      expect(find.byType(EntryForm), findsNothing, reason: 'locked: $asked');
      phone.auth = AuthResult.ok;
      await t.tapOn('Unlock');
      expect(t.widget<EntryForm>(find.byType(EntryForm)).type, type);
    }
  });
}
