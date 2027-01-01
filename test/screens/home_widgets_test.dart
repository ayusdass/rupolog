import 'package:expensetracker/device.dart';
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

  testWidgets('no amount reaches them while amounts are hidden or App Lock is on', (t) async {
    Matcher noAmount = predicate<Map<String, Object>>((m) => !m.values.any((v) => '$v'.contains(RegExp(r'₹\d'))) && m['part'] == -1, 'has no amount');
    final phone = FakeDevice();
    await pumpApp(t, device: phone, budget: 1500000);
    await t.tapLabel('Hide amounts');
    expect(phone.widgets, noAmount);
    expect(phone.widgets, containsPair('spent', '₹••••'));
    await t.tapLabel('Show amounts');
    expect(phone.widgets, containsPair('spent', '₹12,450'));
    await t.pumpWidget(const SizedBox());
    final locked = FakeDevice();
    await pumpApp(t, device: locked, budget: 1500000, lock: AppLock(locked, const LockSetting(on: true)));
    expect(locked.widgets, noAmount);
  });

  testWidgets('with App Lock on they can be allowed to show amounts, which the phone checks first', (t) async {
    final phone = FakeDevice();
    await pumpApp(t, device: phone, budget: 1500000, lock: AppLock(phone, const LockSetting(on: true)));
    await t.tapLabel('Account and settings');
    phone.auth = AuthResult.cancelled;
    await t.tapOn('Show amounts on widgets');
    expect(phone.widgets, containsPair('spent', '₹••••'), reason: 'not confirmed');
    phone.auth = AuthResult.ok;
    await t.tapOn('Show amounts on widgets');
    expect(find.text('Widgets show amounts'), findsOneWidget);
    expect(phone.widgets, containsPair('spent', '₹12,450'));
    expect(phone.saved!.widgets, isTrue);
    await t.tapOn('Lock again');
    await t.tapOn('After 1 minute');
    expect((phone.saved!.minutes, phone.saved!.widgets), (1, true), reason: 'one change keeps the other');
    await t.tapLabel('Back');
    await t.tapLabel('Hide amounts');
    expect(phone.widgets, containsPair('spent', '₹••••'), reason: 'the eye hides them everywhere');
    await t.tapLabel('Show amounts');
    await t.tapLabel('Account and settings');
    final asked = phone.prompts;
    await t.tapOn('Show amounts on widgets');
    expect(phone.widgets, containsPair('spent', '₹••••'));
    expect(phone.prompts, asked, reason: 'hiding needs no check');
  });

  testWidgets('without App Lock there is nothing to allow', (t) async {
    await pumpApp(t);
    await t.tapLabel('Account and settings');
    expect(find.text('Show amounts on widgets'), findsNothing);
  });

  testWidgets('nothing of an account is left on them without one', (t) async {
    final (_, phone) = await startGuest(t);
    expect(phone.widgets, containsPair('spent', 'Sign in first'));
    expect(phone.widgets, containsPair('receive', '–'));
  });

  testWidgets('their buttons open the right form, after App Lock', (t) async {
    for (final (asked, title) in [('out', 'Add expense'), ('in', 'Add money received'), ('any', 'What are you adding?')]) {
      await t.pumpWidget(const SizedBox());
      await pumpApp(t, device: FakeDevice()..asked = asked);
      expect(find.text(title), findsOneWidget, reason: asked);
    }
    await t.pumpWidget(const SizedBox());
    final phone = FakeDevice()
      ..asked = 'out'
      ..auth = AuthResult.cancelled;
    await pumpApp(t, device: phone, lock: AppLock(phone, const LockSetting(on: true)));
    expect(find.byType(EntryForm), findsNothing);
    phone.auth = AuthResult.ok;
    await t.tapOn('Unlock');
    expect(find.byType(EntryForm), findsOneWidget);
  });
}
