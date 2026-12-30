import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  late FakeFirebaseFirestore db;
  late AppData a;
  const lunch = Tx(id: 't1', type: TxType.personal, paise: 24550, date: '2026-12-29', merchant: 'Cafe', note: 'Lunch', createdAt: 7);

  setUp(() {
    db = FakeFirebaseFirestore();
    a = AppData(db, 'A');
  });
  tearDown(() => a.dispose());

  test('a saved entry reads back the same', () async {
    a.saveTxs([lunch]);
    await pumpEventQueue();
    final t = a.txs.single;
    expect(
      (t.id, t.type, t.paise, t.date, t.personId, t.merchant, t.note, t.createdAt),
      ('t1', TxType.personal, 24550, '2026-12-29', null, 'Cafe', 'Lunch', 7),
    );
    expect(a.loaded, isTrue);
  });

  test('saving the same ID replaces it', () async {
    a.saveTxs([lunch]);
    a.saveTxs([const Tx(id: 't1', type: TxType.personal, paise: 100, date: '2026-11-01', createdAt: 7)]);
    await pumpEventQueue();
    expect(a.txs.single.paise, 100);
    expect(a.txs.single.merchant, '');
  });

  test('buying a wish saves the entry and removes the wish together', () async {
    a.saveWish(const Wish(id: 'w1', name: 'Jeans', paise: 199900));
    await pumpEventQueue();
    expect(a.wishes.single.name, 'Jeans');
    a.saveTxs([lunch, const Tx(id: 't2', type: TxType.lent, paise: 5, date: '2026-12-29', personId: 'p', createdAt: 8)], removeWishId: 'w1');
    await pumpEventQueue();
    expect(a.txs.length, 2);
    expect(a.wishes, isEmpty);
  });

  test('people can be added, changed and archived', () async {
    a.savePerson(const Person(id: 'p1', name: 'Rahul', phone: '98555 01001'));
    a.savePerson(const Person(id: 'p1', name: 'Rahul', phone: '', archived: true));
    await pumpEventQueue();
    final p = a.people.single;
    expect((p.name, p.phone, p.archived), ('Rahul', '', true));
  });

  test('delete removes the entry', () async {
    a.saveTxs([lunch]);
    a.deleteTx('t1');
    await pumpEventQueue();
    expect(a.txs, isEmpty);
  });

  test('one account never sees another', () async {
    a.saveTxs([lunch]);
    final b = AppData(db, 'B');
    await pumpEventQueue();
    expect(b.loaded, isTrue);
    expect(b.txs, isEmpty);
    b.dispose();
  });

  test('new IDs are different', () => expect(a.newId(), isNot(a.newId())));

  test('records from stage 1 still load, as Other', () async {
    await db.doc('users/A/transactions/old').set({
      'type': 'personal',
      'paise': 500,
      'date': '2026-12-01',
      'personId': null,
      'merchant': 'Tea',
      'note': '',
      'createdAt': 1,
    });
    await pumpEventQueue();
    expect((a.txs.single.category, a.txs.single.billPaise, a.error), ('Other', null, null));
  });

  test('the new fields, budget and subscriptions read back the same', () async {
    a.saveTxs([
      const Tx(id: 't', type: TxType.personal, paise: 5, date: '2026-12-01', category: 'Food', billPaise: 15, billWays: 3, subscriptionId: 's', createdAt: 1),
    ]);
    a.saveBudget(1500000);
    a.saveSubscription(const Subscription(id: 's', name: 'Rent', paise: 5, next: '2026-12-31', day: 31, category: 'Bills'));
    await pumpEventQueue();
    final t = a.txs.single, s = a.subscriptions.single;
    expect((t.category, t.billPaise, t.billWays, t.subscriptionId, a.budget), ('Food', 15, 3, 's', 1500000));
    expect((s.name, s.paise, s.next, s.day, s.category), ('Rent', 5, '2026-12-31', 31, 'Bills'));
    a.saveBudget(0);
    a.deleteSubscription('s');
    await pumpEventQueue();
    expect((a.budget, a.subscriptions.length), (0, 0));
  });

  test('due subscriptions are added once, and stay deleted or edited', () async {
    a.saveSubscription(const Subscription(id: 's', name: 'Rent', paise: 500, next: '2026-11-30', day: 30, category: 'Bills'));
    await pumpEventQueue();
    expect(a.addDueSubscriptions('2026-12-31'), 2);
    await pumpEventQueue();
    expect((a.txs.length, a.subscriptions.single.next), (2, '2027-01-30'));
    a.deleteTx('s_2026-11-30');
    await pumpEventQueue();
    expect(a.addDueSubscriptions('2026-12-31'), 0);
    await pumpEventQueue();
    expect(a.txs.single.id, 's_2026-12-30');
  });

  test('due payments wait until the server has confirmed the records', () async {
    final old = StaleData(db, 'A')..saveSubscription(const Subscription(id: 's', name: 'Rent', paise: 500, next: '2026-12-30', day: 30, category: 'Bills'));
    addTearDown(old.dispose);
    await pumpEventQueue();
    expect((old.loaded, old.confirmed), (true, false));
    expect(old.addDueSubscriptions('2026-12-31'), 0);
    await pumpEventQueue();
    expect(old.txs, isEmpty);
    old.stale = false;
    old.saveTxs([lunch]);
    old.saveBudget(1);
    old.savePerson(const Person(id: 'p', name: 'P'));
    old.saveWish(const Wish(id: 'w', name: 'W', paise: 1));
    old.saveSubscription(const Subscription(id: 's', name: 'Rent', paise: 501, next: '2026-12-30', day: 30, category: 'Bills'));
    await pumpEventQueue();
    expect(old.confirmed, isTrue);
    expect(old.addDueSubscriptions('2026-12-31'), 1);
  });

  test('an entry already added and edited is not overwritten', () async {
    a.saveSubscription(const Subscription(id: 's', name: 'Rent', paise: 500, next: '2026-12-30', day: 30, category: 'Bills'));
    a.saveTxs([const Tx(id: 's_2026-12-30', type: TxType.personal, paise: 450, date: '2026-12-30', category: 'Bills', createdAt: 1)]);
    await pumpEventQueue();
    a.addDueSubscriptions('2026-12-31');
    await pumpEventQueue();
    expect((a.txs.single.paise, a.subscriptions.single.next), (450, '2027-01-30'));
  });

  test('an own profile picture is kept, can be removed, and a broken one is ignored', () async {
    a.saveUpi('me@bank');
    a.savePicture(dot);
    await pumpEventQueue();
    expect(a.picture, dot);
    expect(a.upi, 'me@bank');
    a.savePicture(null);
    await pumpEventQueue();
    expect(a.picture, isNull);
    await db.doc('users/A/settings/main').set({'picture': '***'});
    await pumpEventQueue();
    expect((a.picture, a.error), (null, null));
  });

  test('erasing an account removes everything of it and nothing of others', () async {
    final b = AppData(db, 'B')..saveTxs([lunch]);
    a
      ..saveTxs([for (var i = 0; i < 850; i++) Tx(id: 'x$i', type: TxType.personal, paise: 100, date: '2026-12-01', createdAt: i)])
      ..savePerson(const Person(id: 'p', name: 'P'))
      ..saveWish(const Wish(id: 'w', name: 'W', paise: 1))
      ..saveSubscription(const Subscription(id: 's', name: 'S', paise: 1, next: '2027-01-01', day: 1, category: 'Bills'))
      ..saveUpi('me@bank');
    await pumpEventQueue();
    await AppData.erase(db, 'A');
    for (final kind in ['transactions', 'people', 'wishes', 'subscriptions', 'settings']) {
      expect((await db.collection('users/A/$kind').get()).docs, isEmpty, reason: kind);
    }
    await pumpEventQueue();
    expect(b.txs.single.id, lunch.id);
    b.dispose();
  });

  test('the budget and UPI ID do not erase each other, and stay in one account', () async {
    a.saveBudget(500);
    a.saveUpi('me@bank');
    a.saveBudget(700);
    final b = AppData(db, 'B');
    await pumpEventQueue();
    expect((a.budget, a.upi, b.budget, b.upi), (700, 'me@bank', 0, ''));
    b.dispose();
  });
}
