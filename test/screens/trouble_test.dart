import 'package:expensetracker/app.dart';
import 'package:expensetracker/device.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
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
    expect(find.text('Add expense'), findsNothing, reason: 'balances are not known yet');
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
    await t.tapLabel('Add transaction');
    await t.fill('Amount in rupees', '50');
    await t.tapOn('Save expense');
    expect(find.text('Overview'), findsOneWidget);
  });
}
