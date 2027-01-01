import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:expensetracker/app.dart';
import 'package:expensetracker/device.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/main.dart' as app;
import 'package:expensetracker/root.dart';
import 'package:expensetracker/session.dart';
import 'package:expensetracker/store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// The brief's acceptance steps for stage 1, on a real Android phone image
/// with the real Firebase libraries and the local emulators.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('lend, repay, edit, buy and reopen', (t) async {
    final device = PhoneDevice();
    final accounts = await app.connect();
    if (await accounts.current.first == null) await accounts.signIn('Aarav');
    final account = (await accounts.current.first)!;
    final session = Session(account: account, accounts: accounts, signOut: () async {}, delete: () async {});
    var data = app.openData(account);
    Future<void> settle() => t.pumpAndSettle(const Duration(milliseconds: 50), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));
    Future<void> tapOn(Finder f) async {
      if (f.hitTestable().evaluate().isEmpty) {
        await t.ensureVisible(f.last);
        await settle();
      }
      await t.tap(f.hitTestable().last);
      await settle();
    }

    /// The database answers a moment after a tap, as it does for a person.
    Future<void> until(bool Function() ok, String what) async {
      for (var i = 0; i < 100 && !ok(); i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(ok(), isTrue, reason: '$what. Saved: ${[for (final x in data.txs) '${x.type.name} ${x.personId} ${x.paise}']}');
      await settle();
    }

    Future<void> shows(String text) => until(() => find.text(text).evaluate().isNotEmpty, 'waiting for $text');
    Finder label(String s) => find.bySemanticsLabel(RegExp('^${RegExp.escape(s)}'));
    Future<void> fill(String field, String text) async {
      await t.enterText(label(field).last, text);
      await settle();
    }

    Future<void> tab(String name) => tapOn(find.descendant(of: find.byType(Dock), matching: find.text(name)));
    Future<void> start(AppData data) async {
      await t.pumpWidget(
        ExpenseApp(key: UniqueKey(), session: session, data: data, today: () => '2026-12-29', device: device, lock: AppLock(device, const LockSetting())),
      );
      for (var i = 0; i < 100 && !data.loaded; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(data.loaded, isTrue, reason: '${data.error}');
      await settle();
    }

    await start(data);
    for (final x in data.txs.toList()) {
      data.deleteTx(x.id);
    }
    for (final w in data.wishes.toList()) {
      data.deleteWish(w.id);
    }
    data.saveBudget(0);
    for (final s in data.subscriptions.toList()) {
      data.deleteSubscription(s.id);
    }
    await until(() => data.txs.isEmpty && data.wishes.isEmpty && data.subscriptions.isEmpty && data.budget == 0, 'an empty account');

    // Sample dates in the past are set through the store; the rest by hand.
    data
      ..savePerson(const Person(id: 'rahul', name: 'Rahul'))
      ..savePerson(const Person(id: 'priya', name: 'Priya'))
      ..savePerson(const Person(id: 'kabir', name: 'Kabir'))
      ..saveTxs(const [
        Tx(id: 'a', type: TxType.lent, paise: 100000, date: '2026-12-05', personId: 'rahul', createdAt: 1),
        Tx(id: 'b', type: TxType.repaymentReceived, paise: 40000, date: '2026-12-10', personId: 'rahul', createdAt: 2),
      ]);
    await until(() => data.txs.length == 2 && data.people.length >= 3, 'the starting records');

    Future<void> add(String who, TxType type, String amount) async {
      await tapOn(label('Add transaction'));
      await tapOn(find.text(type.incoming ? 'Money received' : 'Expense'));
      await fill('Amount in rupees', amount);
      await tapOn(find.text(type.label));
      await tapOn(find.text('Choose person'));
      await tapOn(find.text(who));
      await tapOn(find.text('Save'));
    }

    await add('Priya', TxType.borrowed, '250');
    await add('Kabir', TxType.lent, '900');
    await shows('+₹1,500');
    expect(find.text('−₹250'), findsOneWidget);
    expect(find.text('₹0'), findsOneWidget, reason: 'lending is not spending');

    await tab('People');
    await tapOn(find.text('Rahul'));
    await tapOn(find.text('Gave loan'));
    await tapOn(find.text('Edit'));
    await fill('Amount in rupees', '1200');
    await tapOn(find.text('Save'));
    await until(() => balanceOf(data.txs, 'rahul') == 80000, 'the edited loan');
    expect(data.txs.length, 4, reason: 'an edit never adds an entry');
    await tapOn(label('Back'));
    await tapOn(label('Back'));

    await tapOn(find.text('Priya'));
    await tapOn(find.text('Record payment'));
    await fill('Amount in rupees', '250');
    await tapOn(find.text('Save'));
    await shows('Settled');
    await tapOn(label('Back'));

    await tab('Home');
    await tapOn(label('Add transaction'));
    await tapOn(find.text('Expense'));
    await fill('Paid to', 'Fresh Mart');
    await tapOn(label('Open calculator'));
    for (final k in '120+45.50+80'.split('')) {
      await t.tap(find.byKey(ValueKey('calc$k')));
      await t.pump();
    }
    await settle();
    await tapOn(find.text('Use ₹245.50'));
    await tapOn(find.text('Save expense'));
    await until(() => data.txs.length == 6, 'the purchase');
    await shows('+₹1,700');
    await shows('₹245.50');

    // Stage 2: a budget, a bill split with Kabir, and a subscription that is overdue.
    data.saveBudget(100000);
    await shows('₹754.50 remaining');
    await tapOn(label('Add transaction'));
    await tapOn(find.text('Expense'));
    await fill('Amount in rupees', '1000.01');
    await tapOn(find.text('Split with friends'));
    await tapOn(find.text('Kabir'));
    await tapOn(find.text('Done'));
    await tapOn(find.text('Save expense'));
    await until(() => data.txs.length == 8, 'both halves of the split');
    expect(balanceOf(data.txs, 'kabir'), 140000);
    await shows('₹254.49 remaining');
    data.saveSubscription(const Subscription(id: 'rent', name: 'Rent', paise: 50000, next: '2026-11-29', day: 29, category: 'Bills'));
    await until(() => data.txs.length == 10, 'two overdue payments');
    expect(data.subscriptions.single.next, '2027-01-29');
    await shows('Over your ₹1,000 budget by ₹245.51');
    await tab('Activity');
    await fill('Search transactions', 'rent nov');
    await shows('1 found');

    // Reopen: a fresh connection finds the same records.
    final before = {for (final x in data.txs) x.id: x.paise};
    await t.pumpWidget(const SizedBox());
    data.dispose();
    data = app.openData(account);
    await start(data);
    expect({for (final x in data.txs) x.id: x.paise}, before);
    await shows('+₹2,200');
    expect((data.budget, data.subscriptions.length), (100000, 1));
    await t.pumpWidget(const SizedBox());
    data.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('two accounts, signing out, restoring and working offline', (t) async {
    final accounts = await app.connect(), device = PhoneDevice();
    await accounts.signOut();
    final shop = 'Shop ${DateTime.now().millisecondsSinceEpoch}', offline = '$shop offline';
    Future<void> until(Finder f, {bool gone = false}) async {
      for (var i = 0; i < 150 && f.evaluate().isEmpty != gone; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(f, gone ? findsNothing : findsWidgets);
      await t.pump(const Duration(milliseconds: 600));
    }

    Future<void> tap(Finder f) async {
      await until(f);
      await t.ensureVisible(f.last);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(f.hitTestable().last);
      await t.pump(const Duration(milliseconds: 600));
    }

    Finder label(String s) => find.bySemanticsLabel(RegExp('^${RegExp.escape(s)}'));
    Future<void> buy(String name) async {
      await tap(label('Add transaction'));
      await tap(find.text('Expense'));
      await until(find.text('Save expense'));
      await t.enterText(label('Paid to').last, name);
      await t.enterText(label('Amount in rupees').last, '50');
      FocusManager.instance.primaryFocus?.unfocus();
      await tap(find.text('Save expense'));
      await until(find.text(name));
    }

    Future<void> signIn(String name) async {
      await tap(find.text('Sign in to see your records'));
      await tap(find.text('Continue as $name (test)'));
      // Overview is also there before the records are, when + does nothing yet.
      await until(find.text('Sign in to see your records'), gone: true);
      await until(find.text('Overview'));
    }

    Future<void> signOut() async {
      await tap(label('Account and settings'));
      await until(find.text('Everything is saved to your account'));
      await tap(find.text('Sign out'));
      await until(find.text('Sign out?'));
      await tap(find.text('Sign out'));
      await until(find.text('Sign in to see your records'));
    }

    await t.pumpWidget(Root(accounts: accounts, open: app.openData, today: () => '2026-12-30', device: device, lock: AppLock(device, const LockSetting())));
    await signIn('Meera');
    final meera = (await accounts.current.first)!;
    await buy(shop);

    // Nothing of Meera's is left on the phone, or shown to Aarav.
    await signOut();
    expect(await accounts.current.first, isNull);
    final copy = await FirebaseFirestore.instance.collection('users/${meera.uid}/transactions').get(const GetOptions(source: Source.cache));
    expect(copy.docs, isEmpty);
    await signIn('Aarav');
    await until(find.text(shop), gone: true);
    await signOut();

    // Signing in again brings it back from the account.
    await signIn('Meera');
    await until(find.text(shop));

    // Offline: saved here, said to be waiting, and sent once afterwards.
    await FirebaseFirestore.instance.disableNetwork();
    await buy(offline);
    await tap(label('Account and settings'));
    await until(find.text('Some changes are waiting for the internet'));
    await tap(find.text('Sign out'));
    await until(find.text('Some changes are not in your account yet'));
    await tap(find.text('Stay signed in'));
    await FirebaseFirestore.instance.enableNetwork();
    await until(find.text('Everything is saved to your account'));
    await tap(label('Back'));
    await signOut();
    await signIn('Meera');
    await until(find.text(offline));
    final saved = await FirebaseFirestore.instance
        .collection('users/${meera.uid}/transactions')
        .where('merchant', isEqualTo: offline)
        .get(const GetOptions(source: Source.server));
    expect(saved.docs, hasLength(1));

    // Deleting the account leaves nothing on the server, and Aarav's stays.
    await tap(label('Account and settings'));
    await tap(find.text('Delete account'));
    await until(find.text('This cannot be undone'));
    await t.enterText(label('Type DELETE').last, 'DELETE');
    FocusManager.instance.primaryFocus?.unfocus();
    await tap(find.text('Delete my account'));
    await tap(find.text('Delete everything for ever'));
    await until(find.text('Sign in to see your records'));
    expect(await accounts.current.first, isNull);
    await signIn('Meera');
    final again = (await accounts.current.first)!;
    expect(again.uid, isNot(meera.uid), reason: 'a new, empty account');
    await until(find.textContaining('No transactions yet'));
    await signOut();
    await signIn('Aarav');
    await until(find.text('See all'));
    await t.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 5)));
}
