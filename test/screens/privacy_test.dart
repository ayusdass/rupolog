import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:expensetracker/copy.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  group('a copy of the records', () {
    Future<AppData> records() async {
      final data = AppData(FakeFirebaseFirestore(), 'A')
        ..savePerson(const Person(id: 'r', name: 'Rahul', phone: '+91 98555 01001'))
        ..saveTxs([
          const Tx(id: '1', type: TxType.lent, paise: 60050, date: '2026-12-05', personId: 'r', note: 'Rent, half "now"', createdAt: 1),
          const Tx(id: '2', type: TxType.repaymentReceived, paise: 10000, date: '2026-12-09', personId: 'r', createdAt: 2),
          const Tx(id: '3', type: TxType.personal, paise: 2000, date: '2026-12-08', merchant: '=HYPERLINK("x")', category: 'Food', createdAt: 3),
        ])
        ..saveWish(const Wish(id: 'w', name: 'Lamp', paise: 50000, link: 'https://shop.example/1'))
        ..saveSubscription(const Subscription(id: 's', name: 'Rent', paise: 90000, next: '2027-01-01', day: 1, category: 'Bills'))
        ..saveBudget(1500000)
        ..saveUpi('me@bank');
      await pumpEventQueue();
      addTearDown(data.dispose);
      return data;
    }

    test('has everything, newest first, and opens in a spreadsheet', () async {
      final csv = recordsCsv(await records());
      expect(csv.codeUnitAt(0), 0xFEFF, reason: 'Excel needs this for ₹ and Indian names');
      final lines = csv.substring(1).split('\r\n');
      final at = lines.indexWhere((l) => l.startsWith('Date,Type,Amount'));
      expect(lines[at + 1], '2026-12-09,Got back,100,Rahul,,,,,,');
      expect(lines[at + 3], '2026-12-05,Gave loan,-600.50,Rahul,,,"Rent, half ""now""",,,');
      for (final s in [
        "Rahul,'+91 98555 01001,500.50",
        'Lamp,500,https://shop.example/1',
        'Rent,900,2027-01-01,Bills',
        'Monthly budget,15000',
        'UPI ID,me@bank',
      ]) {
        expect(lines, contains(s), reason: s);
      }
    });

    test('nothing typed can run as a formula', () async {
      expect(recordsCsv(await records()), contains("'=HYPERLINK"));
    });

    testWidgets('is offered in Account, on a phone and in a browser', (t) async {
      for (final web in [false, true]) {
        final phone = FakeDevice()..inBrowser = web;
        await pumpApp(t, device: phone);
        await t.tapLabel('Account and settings');
        await t.tapOn('Download my records');
        expect(phone.copies.single.$1, 'Rupolog-records-2026-12-29.csv');
        expect(phone.copies.single.$2, contains('Book Nook'));
        phone.copyFails = true;
        await t.tapOn('Download my records');
        expect(find.text('The file could not be saved. Please try again.'), findsOneWidget);
        await t.tapLabel('Back');
      }
    });
  });

  testWidgets('the policy and the terms can be read before signing in', (t) async {
    await startGuest(t);
    await t.tapOn('Sign in to see your records');
    for (final page in ['Privacy policy', 'Terms']) {
      await t.tapOn(page);
      expect(find.byType(PageHeader), findsWidgets);
      expect(find.textContaining('Last changed on'), findsOneWidget);
      await t.tapLabel('Back');
      expect(find.text('Continue with Google'), findsOneWidget, reason: 'back at the panel');
    }
  });

  test('without an account the database is not started, so whether it keeps a copy can still be chosen', () {
    final data = AppData.guest(_Untouched());
    expect(data.addDueSubscriptions('2026-12-29'), 0);
    data
      ..refresh()
      ..retry();
    expect((data.loaded, data.confirmed, data.txs.length), (true, true, 0));
    data.dispose();
  });

  group('a shared computer', () {
    testWidgets('is asked about in a browser only', (t) async {
      final (accounts, _) = await startGuest(t);
      await t.tapOn('Sign in to see your records');
      expect(find.text('This is my own device'), findsNothing);
      await t.tapOn('Continue with Google');
      expect(accounts.own, isTrue, reason: 'a phone is one’s own');
    });

    testWidgets('keeps nothing unless the person says it is theirs', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final (accounts, _) = await startGuest(t, web: true);
      await t.tapOn('Sign in to see your records');
      expect(accounts.own, isFalse);
      await t.tapOn('This is my own device');
      expect(accounts.own, isTrue);
      await t.tapOn('This is my own device');
      await t.tapOn('Continue with Google');
      expect((accounts.own, accounts.now), (false, aarav));
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('but a phone’s browser is taken to be one’s own', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final (accounts, _) = await startGuest(t, web: true);
      await t.tapOn('Sign in to see your records');
      expect(find.text('This is my own device'), findsOneWidget);
      expect(accounts.own, isTrue);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}

/// Fails the test if anything is asked of it.
class _Untouched implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation i) => throw StateError('the database was used: ${i.memberName}');
}
