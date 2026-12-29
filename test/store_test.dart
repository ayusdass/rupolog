import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
