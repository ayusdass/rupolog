import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'ledger.dart';

typedef _Json = Map<String, dynamic>;

/// One signed-in user's records, kept in step with Firestore.
///
/// Saves return at once: Firestore updates its local copy immediately and its
/// future does not finish until the phone is online, so nothing waits for it.
class AppData extends ChangeNotifier {
  AppData(this._db, String uid) {
    join(uid);
  }

  /// Nobody is signed in: there is nothing to show, and saving must wait for
  /// [join].
  AppData.guest(this._db);
  bool get guest => _home == null;

  /// Becomes the records of the account that has just signed in, keeping the
  /// screens that are open.
  void join(String uid) {
    _home = _db.collection('users').doc(uid);
    _connect();
    notifyListeners();
  }

  void _connect() {
    _listen('transactions', (docs) => _txs = docs.map(_tx).toList());
    _listen('people', (docs) => _people = docs.map(_person).toList()..sort((a, b) => _byName(a.name, b.name)));
    _listen('wishes', (docs) => _wishes = docs.map(_wish).toList()..sort((a, b) => _byName(a.name, b.name)));
    _listen('subscriptions', (docs) => _subscriptions = docs.map(_subscription).toList()..sort((a, b) => a.next.compareTo(b.next)));
    _listen('settings', (docs) {
      final main = docs.where((d) => d.id == 'main').firstOrNull?.data();
      _budget = main?['budget'] as int? ?? 0;
      _upi = main?['upi'] as String? ?? '';
      try {
        final p = main?['picture'] as String? ?? '';
        _picture = p.isEmpty ? null : base64Decode(p);
      } on FormatException {
        _picture = null;
      }
    });
  }

  /// Listens again, so that [confirmed] waits for the server's word. While the
  /// app was away, what it has may have become old without it being told.
  void refresh() {
    if (guest) return;
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _stale.addAll(_kinds);
    _connect();
  }

  /// Hides the error and listens again: Firestore stops a listener after an error.
  void retry() {
    _error = null;
    refresh();
    notifyListeners();
  }

  final FirebaseFirestore _db;
  DocumentReference<_Json>? _home;
  final _subs = <StreamSubscription<Object?>>[];
  static const _kinds = {'transactions', 'people', 'wishes', 'subscriptions', 'settings'};
  final _seen = <String>{}, _stale = {..._kinds};

  List<Tx>? _txs;
  List<Person>? _people;
  List<Wish>? _wishes;
  List<Subscription>? _subscriptions;
  var _budget = 0;
  var _upi = '';
  Uint8List? _picture;
  Object? _error;

  List<Tx> get txs => _txs ?? const [];
  List<Person> get people => _people ?? const [];
  List<Wish> get wishes => _wishes ?? const [];
  List<Subscription> get subscriptions => _subscriptions ?? const [];

  /// The monthly budget in paise, or 0 for none.
  int get budget => _budget;

  /// The user's own UPI ID for reminders, or empty.
  String get upi => _upi;

  /// The profile picture the user chose instead of Google's, or null.
  Uint8List? get picture => _picture;
  bool get loaded => guest || _seen.length == _kinds.length;

  /// Whether the records are up to date with the account, not just this
  /// phone's copy, which may be old or missing.
  bool get confirmed => guest || loaded && _stale.isEmpty;
  Object? get error => _error;

  Person? person(String? id) => people.where((p) => p.id == id).firstOrNull;
  String newId() => _db.collection('users').doc().id;

  /// Saves everything in one batch, or nothing.
  void saveTxs(List<Tx> txs, {String? removeWishId}) {
    final batch = _db.batch();
    for (final t in txs) {
      batch.set(_doc('transactions', t.id), _txJson(t));
    }
    if (removeWishId != null) batch.delete(_doc('wishes', removeWishId));
    _watch(batch.commit());
  }

  /// Undoes what was just saved or deleted: removes what was new, by its id, and
  /// puts back what was changed or deleted, in one batch. Not after these records
  /// were closed.
  void putBack({
    Iterable<Tx> txs = const [],
    Iterable<String> without = const [],
    Wish? wish,
    String? withoutWish,
    Subscription? subscription,
    String? withoutSubscription,
  }) {
    if (_closed) return;
    final batch = _db.batch();
    for (final id in without) {
      batch.delete(_doc('transactions', id));
    }
    for (final t in txs) {
      batch.set(_doc('transactions', t.id), _txJson(t));
    }
    if (withoutWish != null) batch.delete(_doc('wishes', withoutWish));
    if (wish != null) batch.set(_doc('wishes', wish.id), _wishJson(wish));
    if (withoutSubscription != null) batch.delete(_doc('subscriptions', withoutSubscription));
    if (subscription != null) batch.set(_doc('subscriptions', subscription.id), _subscriptionJson(subscription));
    _watch(batch.commit());
  }

  void deleteTx(String id) => _watch(_doc('transactions', id).delete());
  void savePerson(Person p) => _watch(_doc('people', p.id).set({'name': p.name, 'phone': p.phone, 'archived': p.archived}));
  void saveWish(Wish w) => _watch(_doc('wishes', w.id).set(_wishJson(w)));
  static _Json _wishJson(Wish w) => {'name': w.name, 'paise': w.paise, 'link': w.link};
  void deleteWish(String id) => _watch(_doc('wishes', id).delete());

  void saveBudget(int paise) => _saveSetting('budget', paise);
  void savePicture(Uint8List? picture) => _saveSetting('picture', picture == null ? '' : base64Encode(picture));
  void saveUpi(String upi) => _saveSetting('upi', upi);
  void _saveSetting(String name, Object value) => _watch(_doc('settings', 'main').set({name: value}, SetOptions(merge: true)));
  void saveSubscription(Subscription s) => _watch(_doc('subscriptions', s.id).set(_subscriptionJson(s)));
  void deleteSubscription(String id) => _watch(_doc('subscriptions', id).delete());

  /// Records every subscription payment due by [today]. Returns how many. Old
  /// records could bring back one deleted on another phone, so it waits until
  /// they are [confirmed].
  int addDueSubscriptions(String today) {
    if (guest || !confirmed) return 0;
    final batch = _db.batch();
    var added = 0;
    for (final s in subscriptions) {
      final due = dueEntries(s, today, DateTime.now().millisecondsSinceEpoch);
      if (due.entries.isEmpty) continue;
      // One already there may have been changed since; only move past it.
      for (final t in due.entries.where((t) => !txs.any((x) => x.id == t.id))) {
        batch.set(_doc('transactions', t.id), _txJson(t));
      }
      batch.set(_doc('subscriptions', s.id), _subscriptionJson(due.subscription));
      added += due.entries.length;
    }
    if (added > 0) _watch(batch.commit());
    return added;
  }

  /// Deletes everything an account has saved. Asks the server until nothing is
  /// left, so it needs the internet.
  static Future<void> erase(FirebaseFirestore db, String uid) async {
    for (final kind in _kinds) {
      final all = db.collection('users').doc(uid).collection(kind);
      while (true) {
        final some = await all.limit(400).get(const GetOptions(source: Source.server));
        if (some.docs.isEmpty) break;
        final batch = db.batch();
        for (final d in some.docs) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
    }
  }

  DocumentReference<_Json> _doc(String kind, String id) => _home!.collection(kind).doc(id);

  void _listen(String kind, void Function(List<QueryDocumentSnapshot<_Json>>) read) {
    _subs.add(
      _home!.collection(kind).snapshots(includeMetadataChanges: true).listen((s) {
        try {
          read(s.docs);
        } catch (e) {
          return _fail(e); // an unreadable record must not pass for missing ones
        }
        _seen.add(kind);
        fromCache(s.metadata) ? _stale.add(kind) : _stale.remove(kind);
        notifyListeners();
      }, onError: _fail),
    );
  }

  @visibleForTesting
  bool fromCache(SnapshotMetadata m) => m.isFromCache;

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

  static _Json _txJson(Tx t) => {
    'type': t.type.name,
    'paise': t.paise,
    'date': t.date,
    'personId': t.personId,
    'merchant': t.merchant,
    'note': t.note,
    'createdAt': t.createdAt,
    'category': t.category,
    'billPaise': t.billPaise,
    'billWays': t.billWays,
    'subscriptionId': t.subscriptionId,
    'imported': t.imported,
    'reference': t.reference,
  };

  static Tx _tx(QueryDocumentSnapshot<_Json> doc) {
    final d = doc.data(), type = TxType.values.byName(d['type'] as String);
    return Tx(
      id: doc.id,
      type: type,
      paise: d['paise'] as int,
      date: d['date'] as String,
      personId: d['personId'] as String?,
      merchant: d['merchant'] as String,
      note: d['note'] as String,
      createdAt: d['createdAt'] as int,
      // Stage 1 records have none of these.
      category: d['category'] as String? ?? (type == TxType.personal ? 'Other' : ''),
      billPaise: d['billPaise'] as int?,
      billWays: d['billWays'] as int?,
      subscriptionId: d['subscriptionId'] as String?,
      imported: d['imported'] as bool? ?? false,
      reference: d['reference'] as String? ?? '',
    );
  }

  static _Json _subscriptionJson(Subscription s) => {'name': s.name, 'paise': s.paise, 'next': s.next, 'day': s.day, 'category': s.category};
  static Subscription _subscription(QueryDocumentSnapshot<_Json> d) => Subscription(
    id: d.id,
    name: d['name'] as String,
    paise: d['paise'] as int,
    next: d['next'] as String,
    day: d['day'] as int,
    category: d['category'] as String,
  );
  static Person _person(QueryDocumentSnapshot<_Json> d) =>
      Person(id: d.id, name: d['name'] as String, phone: d['phone'] as String, archived: d['archived'] as bool);
  static Wish _wish(QueryDocumentSnapshot<_Json> d) =>
      Wish(id: d.id, name: d['name'] as String, paise: d['paise'] as int, link: d.data()['link'] as String? ?? '');
}
