import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

const rent = Subscription(id: 'rent', name: 'Rent', paise: 500000, next: '2026-12-31', day: 31, category: 'Bills');
const music = Subscription(id: 'music', name: 'Music plan', paise: 11900, next: '2027-01-12', day: 12, category: 'Fun');

void main() {
  Future<void> open(WidgetTester t) async {
    await t.tapOn('Personal expenses');
    await t.tapOn('Subscriptions');
  }

  testWidgets('shows the monthly total and the next dates', (t) async {
    final d = await pumpApp(t, subscriptions: const [music, rent]);
    await t.tapOn('Personal expenses');
    expect(find.text('₹5,119 a month'), findsOneWidget);
    await t.tapOn('Subscriptions');
    for (final s in ['₹5,119', 'Next on 31 Dec', 'Next on 12 Jan 2027']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(d.txs.length, 18, reason: 'nothing is due yet');
  });

  testWidgets('adding one due today records it at once', (t) async {
    final d = await pumpApp(t);
    await open(t);
    expect(find.text('Add a phone recharge, rent or anything you pay monthly.'), findsOneWidget);
    await t.tapOn('Add subscription');
    await t.tapOn(find.widgetWithText(PillButton, 'Add subscription'));
    expect(find.text('Enter a name.'), findsOneWidget);
    await t.fill('Name', 'Phone recharge');
    await t.fill('Amount each month in rupees', 'x');
    expect(find.text('Only numbers are allowed.'), findsOneWidget);
    await t.fill('Amount each month in rupees', '299');
    await t.tapOn(find.widgetWithText(PillButton, 'Add subscription'));
    final x = newestFirst(d.txs).first;
    expect((x.merchant, x.paise, x.date, x.category), ('Phone recharge', 29900, '2026-12-29', 'Bills'));
    expect(d.subscriptions.single.next, '2027-01-29');
    expect(find.text('Next on 29 Jan 2027'), findsOneWidget);
  });

  testWidgets('a date that has passed is refused', (t) async {
    var now = '2026-12-29';
    final d = await pumpApp(t, today: () => now);
    await open(t);
    await t.tapOn('Add subscription');
    await t.fill('Name', 'Rent');
    await t.fill('Amount each month in rupees', '5000');
    now = '2026-12-30';
    await t.tapOn(find.widgetWithText(PillButton, 'Add subscription'));
    expect(find.text('Choose today or a later date.'), findsOneWidget);
    expect(d.subscriptions, isEmpty);
  });

  testWidgets('due payments are added on opening and on coming back', (t) async {
    var now = '2026-12-31';
    final d = await pumpApp(t, today: () => now, subscriptions: const [rent]);
    expect(d.txs.where((x) => x.subscriptionId == 'rent').length, 1);
    now = '2027-02-28';
    for (final s in ['inactive', 'hidden', 'paused', 'hidden', 'inactive', 'resumed']) {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.values.byName(s));
    }
    await t.pumpAndSettle();
    expect(
      [
        for (final x in d.txs)
          if (x.subscriptionId == 'rent') x.date,
      ]..sort(),
      ['2026-12-31', '2027-01-31', '2027-02-28'],
    );
    expect(d.subscriptions.single.next, '2027-03-31');
  });

  testWidgets('an added entry can be deleted for good, and says where it came from', (t) async {
    final d = await pumpApp(t, today: () => '2026-12-31', subscriptions: const [rent]);
    await t.tapOn('Rent');
    expect(find.text('Added by a subscription'), findsOneWidget);
    await t.tapOn('Edit');
    await t.tapOn('Delete');
    await t.tapOn(find.widgetWithText(PillButton, 'Delete'));
    await t.tab('Activity');
    await t.tab('Home');
    expect(d.txs.where((x) => x.subscriptionId == 'rent'), isEmpty);
  });

  testWidgets('changing and removing keep past entries', (t) async {
    final d = await pumpApp(t, today: () => '2026-12-31', subscriptions: const [rent]);
    await open(t);
    await t.tapOn('Next on 31 Jan 2027');
    await t.fill('Amount each month in rupees', '5500');
    await t.tapOn('Save changes');
    expect((d.subscriptions.single.paise, d.subscriptions.single.day), (550000, 31));
    expect(d.txs.firstWhere((x) => x.subscriptionId == 'rent').paise, 500000);
    await t.tapOn('Next on 31 Jan 2027');
    await t.tapOn('Remove');
    expect(d.subscriptions, isEmpty);
    expect(d.txs.where((x) => x.subscriptionId == 'rent').length, 1);
  });

  testWidgets('does not claim to add a payment that is already there', (t) async {
    await pumpApp(t, today: () => '2026-12-31', subscriptions: const [rent]);
    await open(t);
    await t.tapOn('Next on 31 Jan 2027');
    await t.tapOn('Next payment date');
    await t.tapOn(find.byTooltip('Previous month'));
    await t.tapOn('31');
    await t.tapOn('OK');
    await t.tapOn('Save changes');
    expect(find.text('Saved, and added for today'), findsNothing);
    expect(find.text('Saved'), findsOneWidget);
  });
}
