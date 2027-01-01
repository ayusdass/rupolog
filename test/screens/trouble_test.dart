import 'package:expensetracker/app.dart';
import 'package:expensetracker/device.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.views.first;
    view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(view.reset);
  });

  const broken = {'type': 'gift'};
  const lunch = Tx(id: 'ok', type: TxType.personal, paise: 5000, date: '2026-12-29', merchant: 'Cafe', createdAt: 1);

  testWidgets('a failed load never looks like an empty account, and can be tried again', (t) async {
    final db = FakeFirebaseFirestore(), bad = db.doc('users/A/transactions/bad');
    await bad.set(broken);
    final data = AppData(db, 'A');
    addTearDown(data.dispose);
    await t.pumpWidget(
      ExpenseApp(session: testSession, data: data, today: () => '2026-12-29', device: FakeDevice(), lock: AppLock(FakeDevice(), const LockSetting())),
    );
    await t.pumpAndSettle();
    expect(find.text('Your records could not be loaded.'), findsOneWidget);
    expect(find.text('Overview'), findsNothing);
    expect(find.textContaining('No transactions yet'), findsNothing);
    await t.tapLabel('Add transaction');
    expect(find.text('What are you adding?'), findsNothing, reason: 'balances are not known yet');
    await t.tapOn('Try again');
    expect(find.text('Your records could not be loaded.'), findsOneWidget, reason: 'still broken, so still says so');
    await bad.delete();
    data.saveTxs([lunch]);
    await t.pumpAndSettle();
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Cafe'), findsOneWidget);
  });

  testWidgets('trouble later shows on every screen and hiding it reconnects', (t) async {
    final db = FakeFirebaseFirestore(), bad = db.doc('users/A/transactions/bad');
    final data = AppData(db, 'A')..savePerson(const Person(id: 'p', name: 'Rahul'));
    addTearDown(data.dispose);
    await t.pumpWidget(
      ExpenseApp(session: testSession, data: data, today: () => '2026-12-29', device: FakeDevice(), lock: AppLock(FakeDevice(), const LockSetting())),
    );
    await t.pumpAndSettle();
    await t.tab('People');
    await t.tapOn('Rahul');
    await bad.set(broken);
    await t.pumpAndSettle();
    const message = 'Your records could not be saved or loaded just now. Tap to try again.';
    expect(find.text(message), findsOneWidget);
    await bad.delete();
    data.saveTxs([lunch]);
    await t.tapOn(message);
    expect(find.text(message), findsNothing);
    expect(data.txs.single.merchant, 'Cafe');
  });

  testWidgets('a new phone without internet does not look like an empty account', (t) async {
    final data = StaleData(FakeFirebaseFirestore(), 'A');
    addTearDown(data.dispose);
    await t.pumpWidget(
      ExpenseApp(session: testSession, data: data, today: () => '2026-12-29', device: FakeDevice(), lock: AppLock(FakeDevice(), const LockSetting())),
    );
    await t.pumpAndSettle();
    expect(find.text('Waiting for the internet. Records saved to your account will appear here.'), findsOneWidget);
    expect(find.text('Overview'), findsNothing);
    // Adding still works, and shows what is on this phone.
    await t.add();
    await t.fill('Amount in rupees', '50');
    await t.tapOn('Save expense');
    expect(find.text('Overview'), findsOneWidget);
  });

  Future<void> show(WidgetTester t, AppData data, {String Function()? today}) async {
    addTearDown(data.dispose);
    await t.pumpWidget(
      ExpenseApp(session: testSession, data: data, today: today ?? () => '2026-12-29', device: FakeDevice(), lock: AppLock(FakeDevice(), const LockSetting())),
    );
    await t.pumpAndSettle();
  }

  testWidgets('says when it shows only this phone’s copy, but not for a moment’s delay', (t) async {
    const line = 'No internet. Showing only what is saved on this device.';
    final data = StaleData(FakeFirebaseFirestore(), 'A')..savePerson(const Person(id: 'p', name: 'Rahul'));
    await show(t, data);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text(line), findsNothing);
    await t.pump(const Duration(seconds: 5));
    expect(find.text(line), findsOneWidget);
    data.stale = false;
    data.refresh();
    await t.pumpAndSettle();
    expect(find.text(line), findsNothing);
  });

  // As on a real phone right after the first sign-in, when the server takes a moment.
  testWidgets('waiting for the records leaves you on the tab you were on', (t) async {
    final data = StaleData(FakeFirebaseFirestore(), 'A')..stale = false;
    await show(t, data);
    await t.tab('People');
    data.stale = true;
    data.refresh();
    await t.pumpAndSettle();
    expect(find.textContaining('Waiting for the internet'), findsOneWidget);
    data.stale = false;
    data.refresh();
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Add person').hitTestable(), findsOneWidget);
    expect(find.text('Overview').hitTestable(), findsNothing);
    data.stale = true;
    data.refresh();
    await t.pumpAndSettle();
    await t.tab('Activity'); // tapped while waiting
    data.stale = false;
    data.refresh();
    await t.pumpAndSettle();
    expect(find.text('Activity').hitTestable(), findsNWidgets(2), reason: 'its title and its tab');
  });

  testWidgets('opened again after days, due payments wait for fresh records', (t) async {
    var today = '2026-12-29';
    final data = StaleData(FakeFirebaseFirestore(), 'A')
      ..stale = false
      ..saveSubscription(const Subscription(id: 's', name: 'Rent', paise: 500, next: '2026-12-30', day: 30, category: 'Bills'));
    await show(t, data, today: () => today);
    expect(data.confirmed, isTrue);
    today = '2026-12-31';
    data.stale = true; // what the phone has is now old
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pumpAndSettle();
    expect(data.txs, isEmpty);
    data.stale = false;
    data.refresh();
    await t.pumpAndSettle();
    expect(data.txs.single.id, 's_2026-12-30');
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('the account can be reached when records cannot be shown', (t) async {
    final db = FakeFirebaseFirestore();
    await db.doc('users/A/transactions/bad').set(broken);
    await show(t, AppData(db, 'A'));
    await t.tapOn('Account');
    expect(find.text('Sign out'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await show(t, StaleData(FakeFirebaseFirestore(), 'A'));
    await t.tapOn('Account');
    expect(find.text('Sign out'), findsOneWidget);
  });
}
