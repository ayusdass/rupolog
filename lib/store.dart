import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'ledger.dart';

typedef _Json = Map<String, dynamic>;

/// One signed-in user's records, kept in step with Firestore.
///
/// Saves return at once: Firestore updates its local copy immediately and its
/// future does not finish until the phone is online, so nothing waits for it.
class AppData extends ChangeNotifier {
  AppData(this._db, String uid) : _home = _db.collection('users').doc(uid) {
    _connect();
  }

  void _connect() {
    _listen('transactions', (docs) => _txs = docs.map(_tx).toList());
    _listen('people', (docs) => _people = docs.map(_person).toList()..sort((a, b) => _byName(a.name, b.name)));
    _listen('wishes', (docs) => _wishes = docs.map(_wish).toList()..sort((a, b) => _byName(a.name, b.name)));
  }

  /// Hides the error and listens again: Firestore stops a listener after an error.
  void retry() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _error = null;
    _connect();
    notifyListeners();
  }

  final FirebaseFirestore _db;
  final DocumentReference<_Json> _home;
  final _subs = <StreamSubscription<Object?>>[];
  final _seen = <String>{};

  List<Tx>? _txs;
  List<Person>? _people;
  List<Wish>? _wishes;
  Object? _error;

  List<Tx> get txs => _txs ?? const [];
  List<Person> get people => _people ?? const [];
  List<Wish> get wishes => _wishes ?? const [];
  bool get loaded => _seen.length == 3;
  Object? get error => _error;

  Person? person(String? id) => people.where((p) => p.id == id).firstOrNull;
  String newId() => _home.collection('transactions').doc().id;

  /// Saves everything in one batch, or nothing.
  void saveTxs(List<Tx> txs, {String? removeWishId}) {
    final batch = _db.batch();
    for (final t in txs) {
      batch.set(_doc('transactions', t.id), {
        'type': t.type.name,
        'paise': t.paise,
        'date': t.date,
        'personId': t.personId,
        'merchant': t.merchant,
        'note': t.note,
        'createdAt': t.createdAt,
      });
    }
    if (removeWishId != null) batch.delete(_doc('wishes', removeWishId));
    _watch(batch.commit());
  }

  void deleteTx(String id) => _watch(_doc('transactions', id).delete());
  void savePerson(Person p) => _watch(_doc('people', p.id).set({'name': p.name, 'phone': p.phone, 'archived': p.archived}));
  void saveWish(Wish w) => _watch(_doc('wishes', w.id).set({'name': w.name, 'paise': w.paise}));
  void deleteWish(String id) => _watch(_doc('wishes', id).delete());

  DocumentReference<_Json> _doc(String kind, String id) => _home.collection(kind).doc(id);

  void _listen(String kind, void Function(List<QueryDocumentSnapshot<_Json>>) read) {
    _subs.add(
      _home.collection(kind).snapshots().listen((s) {
        try {
          read(s.docs);
        } catch (e) {
          return _fail(e); // an unreadable record must not pass for missing ones
        }
        _seen.add(kind);
        notifyListeners();
      }, onError: _fail),
    );
  }

  void _watch(Future<void> write) => unawaited(write.catchError(_fail));

  void _fail(Object e) {
    if (_closed) return;
    _error = e;
    notifyListeners();
  }

  var _closed = false;
  @override
  void dispose() {
    _closed = true;
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  static int _byName(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());

  static Tx _tx(QueryDocumentSnapshot<_Json> d) => Tx(
    id: d.id,
    type: TxType.values.byName(d['type'] as String),
    paise: d['paise'] as int,
    date: d['date'] as String,
    personId: d['personId'] as String?,
    merchant: d['merchant'] as String,
    note: d['note'] as String,
    createdAt: d['createdAt'] as int,
  );
  static Person _person(QueryDocumentSnapshot<_Json> d) =>
      Person(id: d.id, name: d['name'] as String, phone: d['phone'] as String, archived: d['archived'] as bool);
  static Wish _wish(QueryDocumentSnapshot<_Json> d) => Wish(id: d.id, name: d['name'] as String, paise: d['paise'] as int);
}
