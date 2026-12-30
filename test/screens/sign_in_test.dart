import 'package:expensetracker/device.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/root.dart';
import 'package:expensetracker/screens/sign_in.dart';
import 'package:expensetracker/session.dart';
import 'package:expensetracker/store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FakeAccounts accounts;
  late FakeDevice phone;
  late List<AppData> opened;
  const lunch = Tx(id: 'a', type: TxType.personal, paise: 5000, date: '2026-12-29', merchant: 'Cafe', createdAt: 1);
  const button = 'Continue with Google', already = 'Sign in to see your records';

  setUp(() async {
    db = FakeFirebaseFirestore();
    accounts = FakeAccounts();
    phone = FakeDevice();
    opened = [];
    final a = AppData(db, 'A')..saveTxs([lunch]);
    await pumpEventQueue();
    a.dispose();
  });

  Future<void> start(WidgetTester t, {AppLock? lock, bool deleted = false, Size size = const Size(393, 852), double textScale = 1}) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpWidget(
      Root(
        accounts: accounts,
        deleted: deleted,
        open: (a) {
          opened.add(a == null ? AppData.guest(db) : AppData(db, a.uid));
          return opened.last;
        },
        today: () => '2026-12-29',
        device: phone,
        lock: lock ?? AppLock(phone, const LockSetting()),
      ),
    );
    await t.pumpAndSettle();
  }

  /// From Home, as someone does who already has records.
  Future<void> signIn(WidgetTester t) async {
    await t.tapOn(already);
    await t.tapOn(button);
  }

  Future<void> askToLeave(WidgetTester t) async {
    await t.tapLabel('Account and settings');
    await t.tapOn('Sign out');
  }

  testWidgets('signs in and shows that account’s records', (t) async {
    await start(t);
    expect(find.text('Overview'), findsOneWidget, reason: 'straight into the app');
    expect(find.text('Cafe'), findsNothing);
    await t.tapOn(already);
    expect(find.textContaining('could technically see'), findsOneWidget);
    await t.tapOn(button);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text(already), findsNothing);
    expect(find.text('Cafe'), findsOneWidget);
    await t.tapLabel('Account and settings');
    expect(find.text('Aarav'), findsOneWidget);
    expect(find.text('aarav@example.com'), findsOneWidget);
    expect(find.text('Everything is saved to your account'), findsOneWidget);
  });

  testWidgets('the Google button carries Google’s logo', (t) async {
    await start(t);
    await t.tapOn(already);
    final logo = find.descendant(of: find.byType(GoogleButton), matching: find.byType(SvgPicture));
    expect(logo, findsOneWidget);
    expect(t.getRect(logo).right, lessThan(t.getRect(find.text(button)).left), reason: 'before the words');
    expect(t.widget<SvgPicture>(logo).colorFilter, isNull, reason: 'in its own colours');
  });

  testWidgets('saving asks for an account, and keeps what was typed', (t) async {
    await start(t);
    await t.add();
    await t.fill('Paid to', 'Tea stall');
    await t.fill('Amount in rupees', '20');
    await t.tapOn('Save expense');
    expect(find.text('Sign in to save this'), findsOneWidget);
    expect(find.text('Saved'), findsNothing);
    await t.tapOn('Not now');
    expect(find.text('Tea stall'), findsOneWidget, reason: 'still in the form');
    expect(find.text('Save expense'), findsOneWidget);
    await t.tapOn('Save expense');
    await t.tapOn(button);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Tea stall'), findsOneWidget);
    expect(find.text('Cafe'), findsOneWidget, reason: 'with what was already there');
    expect(opened, hasLength(1), reason: 'the same records, now joined to the account');
    final saved = await db.collection('users/A/transactions').get();
    expect(saved.docs, hasLength(2));
  });

  testWidgets('everything else that saves asks first too', (t) async {
    accounts.result = SignInResult.cancelled;
    await start(t);
    Future<void> asks(String save) async {
      await t.tapOn(save);
      expect(find.text('Sign in to save this'), findsOneWidget, reason: save);
      await t.tapOn('Not now');
      await t.tapOn('Cancel');
    }

    await t.tab('People');
    await t.tapLabel('Add person');
    await t.fill('Name', 'Asha');
    await asks('Add person');
    await t.tab('Wishlist');
    await t.tapOn('Add item');
    await t.fill('What do you want to buy?', 'Lamp');
    await t.fill('Price', '500');
    await asks('Add item');
    await t.tab('Home');
    await t.tapOn('Personal');
    await t.tapOn('Monthly budget');
    await t.fill('Most you want', '5000');
    await asks('Save budget');
    await t.tapOn('Subscriptions');
    await t.tapOn('Add subscription');
    await t.fill('Name', 'Rent');
    await t.fill('Amount', '900');
    await asks('Add subscription');
    await t.tapLabel('Back');
    await t.tapLabel('Back');
    await t.tapLabel('Account and settings');
    await t.tapOn('My UPI ID');
    await t.fill('UPI ID', 'me@bank');
    await asks('Save');
    expect((await db.collectionGroup('people').get()).docs, isEmpty);
  });

  testWidgets('Account says nobody is signed in, and offers only what works', (t) async {
    await start(t);
    await t.tapLabel('Account and settings');
    expect(find.text('You are not signed in'), findsOneWidget);
    for (final s in ['Sign out', 'Delete account', 'App Lock']) {
      expect(find.text(s), findsNothing, reason: s);
    }
    expect(find.text('Privacy policy'), findsOneWidget);
    await t.tapOn('Sign in');
    await t.tapOn(button);
    expect(find.text('aarav@example.com'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('says why signing in did not work', (t) async {
    await start(t);
    await t.tapOn(already);
    for (final (result, text) in [
      (SignInResult.cancelled, 'You are not signed in yet.'),
      (SignInResult.offline, 'No internet. Signing in the first time needs a connection.'),
      (SignInResult.failed, 'Signing in did not work. Check your internet and try again.'),
    ]) {
      accounts.result = result;
      await t.tapOn(button);
      expect(find.text(text), findsOneWidget);
      expect(find.text(button), findsOneWidget);
    }
    accounts.result = SignInResult.ok;
    await t.tapOn(button);
    expect(find.text('Overview'), findsOneWidget);
  });

  testWidgets('a page loaded again after deleting an account says so', (t) async {
    await start(t, deleted: true, size: const Size(1440, 900));
    expect(find.text('Your account and all its records are deleted.'), findsOneWidget);
    expect(find.text(already), findsOneWidget);
  });

  testWidgets('someone already signed in goes straight in, through App Lock', (t) async {
    accounts.now = aarav;
    phone.auth = AuthResult.cancelled;
    await start(t, lock: AppLock(phone, const LockSetting(on: true)));
    expect(find.text(button), findsNothing);
    expect(find.text('Locked'), findsOneWidget);
    phone.auth = AuthResult.ok;
    await t.tapOn('Unlock');
    expect(find.text('Cafe'), findsOneWidget);
  });

  testWidgets('signing out asks first and leaves nothing behind', (t) async {
    accounts.now = aarav;
    await start(t);
    await askToLeave(t);
    expect(find.text('Sign out?'), findsOneWidget);
    await t.tapOn('Cancel');
    expect(accounts.now, aarav);
    await t.tapOn('Sign out');
    await t.tapOn(find.text('Sign out'));
    expect(accounts.now, isNull);
    expect(find.text(already), findsOneWidget);
    expect(find.text('Cafe', skipOffstage: false), findsNothing);
    expect(find.text('Aarav', skipOffstage: false), findsNothing);
    expect(() => opened.first.addListener(() {}), throwsA(anything), reason: 'the old records are closed');
  });

  testWidgets('another account sees only its own records', (t) async {
    accounts.now = aarav;
    await start(t);
    await askToLeave(t);
    await t.tapOn(find.text('Sign out'));
    accounts.next = meera;
    await signIn(t);
    expect(find.text('Overview'), findsOneWidget, reason: 'starts at Home');
    expect(find.text('Cafe', skipOffstage: false), findsNothing);
    expect(find.textContaining('No transactions yet'), findsOneWidget);
  });

  testWidgets('warns when changes have not reached the account', (t) async {
    accounts
      ..now = aarav
      ..sent = false;
    await start(t);
    await t.tapLabel('Account and settings');
    expect(find.text('Some changes are waiting for the internet'), findsOneWidget);
    await t.tapOn('Sign out');
    expect(find.text('Some changes are not in your account yet'), findsOneWidget);
    await t.tapOn('Stay signed in');
    expect(accounts.now, aarav);
    await t.tapOn('Sign out');
    await t.tapOn('Sign out and lose them');
    expect(find.text(already), findsOneWidget);
  });

  testWidgets('a sign-out that fails goes back to the records', (t) async {
    accounts
      ..now = aarav
      ..signOutFails = true;
    await start(t);
    await askToLeave(t);
    await t.tapOn(find.text('Sign out'));
    expect(find.text('Cafe'), findsOneWidget);
    expect(find.text('Signing out did not work. Please try again.'), findsOneWidget);
  });

  testWidgets('fits a small screen with very large text', (t) async {
    await start(t, size: const Size(320, 640), textScale: 2);
    expect(t.takeException(), isNull);
    await signIn(t);
    expect(t.takeException(), isNull);
    await t.tapLabel('Account and settings');
    expect(t.takeException(), isNull);
  });

  testWidgets('App Lock covers the next sign-in after signing out', (t) async {
    accounts.now = aarav;
    await start(t, lock: AppLock(phone, const LockSetting(on: true)));
    await t.unlock();
    phone.auth = AuthResult.cancelled;
    await askToLeave(t);
    await t.tapOn(find.text('Sign out'));
    expect(find.text('Locked'), findsNothing, reason: 'nothing to hide yet');
    await signIn(t);
    expect(phone.prompts, 2, reason: 'asks the next person by itself');
    expect(find.text('Locked'), findsOneWidget);
    expect(find.semantics.byLabel('Overview').evaluate(), isEmpty, reason: 'neither shown nor read aloud');
    expect(find.text('Overview').hitTestable(), findsNothing);
  });

  group('deleting the account', () {
    const button = 'Delete my account';
    Future<void> openIt(WidgetTester t) async {
      accounts.now = aarav;
      await start(t);
      await t.tapLabel('Account and settings');
      await t.tapOn('Delete account');
    }

    testWidgets('says what is lost and needs the typed word', (t) async {
      final a = AppData(db, 'A')
        ..savePerson(const Person(id: 'r', name: 'Rahul'))
        ..saveTxs([const Tx(id: 'l', type: TxType.lent, paise: 60000, date: '2026-12-01', personId: 'r', createdAt: 1)]);
      addTearDown(a.dispose);
      await openIt(t);
      for (final s in ['This cannot be undone', '2 transactions', '1 person, with everything you gave and took', '0 wishlist items']) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      expect(find.textContaining('People still owe you ₹600.'), findsOneWidget);
      await t.tapOn(button);
      expect(find.text('Last chance'), findsNothing);
      await t.fill('Type DELETE', 'delet');
      await t.tapOn(button);
      expect(find.text('Last chance'), findsNothing);
      await t.fill('Type DELETE', 'delete');
      await t.tapOn(button);
      expect(find.text('Last chance'), findsOneWidget);
      await t.tapOn('Keep my account');
      expect((accounts.deleted, accounts.now), (0, aarav));
    });

    testWidgets('deletes nothing unless Google confirms who it is', (t) async {
      await openIt(t);
      await t.fill('Type DELETE', 'DELETE');
      for (final (result, text) in [
        (SignInResult.cancelled, 'Google did not confirm it is you. Nothing was deleted.'),
        (SignInResult.otherAccount, 'That was a different Google account. Nothing was deleted.'),
        (SignInResult.offline, 'No internet. Nothing was deleted.'),
      ]) {
        accounts.confirmed = result;
        await t.tapOn(button);
        await t.tapOn('Delete everything for ever');
        expect(find.text(text), findsOneWidget);
        expect(accounts.deleted, 0);
      }
    });

    testWidgets('then deletes and starts afresh', (t) async {
      await openIt(t);
      await t.fill('Type DELETE', 'DELETE');
      await t.tapOn(button);
      await t.tapOn('Delete everything for ever');
      expect(accounts.deleted, 1);
      expect(find.text(already), findsOneWidget);
      expect(find.text('Your account and all its records are deleted.'), findsOneWidget);
    });

    testWidgets('trouble brings the records back on screen and says so', (t) async {
      accounts.deleteFails = true;
      await openIt(t);
      await t.fill('Type DELETE', 'DELETE');
      await t.tapOn(button);
      await t.tapOn('Delete everything for ever');
      expect(find.text('Cafe'), findsOneWidget);
      expect(find.text('Not everything could be deleted. Check your internet and try again.'), findsOneWidget);
    });
  });
}
