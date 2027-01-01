import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:expensetracker/about.dart';
import 'package:expensetracker/app.dart';
import 'package:expensetracker/device.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/root.dart';
import 'package:expensetracker/session.dart';
import 'package:expensetracker/receipt.dart';
import 'package:expensetracker/renewals.dart';
import 'package:expensetracker/store.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show SnapshotMetadata;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'sample.dart' as sample;

/// Starts the real app on an in-memory database.
Future<AppData> pumpApp(
  WidgetTester t, {
  List<Tx>? txs,
  List<Person>? people,
  List<Wish>? wishes,
  int budget = 0,
  FakeDevice? device,
  AppLock? lock,
  List<Subscription> subscriptions = const [],
  String Function()? today,
  Size size = const Size(393, 852),
  double textScale = 1,
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  final data = AppData(FakeFirebaseFirestore(), 'A');
  data.saveTxs(txs ?? sample.sampleTxs);
  (people ?? sample.samplePeople).forEach(data.savePerson);
  (wishes ?? sample.sampleWishes).forEach(data.saveWish);
  if (budget > 0) data.saveBudget(budget);
  subscriptions.forEach(data.saveSubscription);
  addTearDown(data.dispose);
  final phone = device ?? FakeDevice();
  await t.pumpWidget(
    ExpenseApp(session: testSession, data: data, today: today ?? () => sample.today, device: phone, lock: lock ?? AppLock(phone, const LockSetting())),
  );
  await t.pumpAndSettle();
  return data;
}

/// Starts the app with nobody signed in.
Future<(FakeAccounts, FakeDevice)> startGuest(WidgetTester t, {bool web = false, FakeDevice? device, AppLock? lock, Account? now}) async {
  t.view
    ..physicalSize = const Size(393, 852)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final accounts = FakeAccounts(now), phone = device ?? (FakeDevice()..inBrowser = web), db = FakeFirebaseFirestore();
  await t.pumpWidget(
    Root(
      accounts: accounts,
      open: (a) => a == null ? AppData.guest(db) : AppData(db, a.uid),
      today: () => sample.today,
      device: phone,
      lock: lock ?? AppLock(phone, const LockSetting()),
    ),
  );
  await t.pumpAndSettle();
  return (accounts, phone);
}

extension Steps on WidgetTester {
  Future<void> tapOn(Object what) async {
    final all = what is Finder ? what : find.text(what as String), shown = all.hitTestable();
    final f = shown.evaluate().isEmpty ? all.last : shown.last;
    await ensureVisible(f);
    await pumpAndSettle();
    await tap(f);
    await pumpAndSettle();
  }

  Future<void> tapLabel(String label) => tapOn(find.bySemanticsLabel(label));

  /// Taps Unlock if the app did not open by itself.
  Future<void> unlock() async {
    if (find.text('Unlock').evaluate().isNotEmpty) await tapOn('Unlock');
  }

  /// Presses + and says what to add.
  Future<void> add([String what = 'Expense']) async {
    await tapLabel('Add transaction');
    await tapOn(what);
  }

  Future<void> tab(String name) async {
    await tap(find.descendant(of: find.byType(Dock), matching: find.text(name)));
    await pumpAndSettle();
  }

  Future<void> fill(String field, String text) async {
    await enterText(find.bySemanticsLabel(RegExp('^${RegExp.escape(field)}')).last, text);
    await pumpAndSettle();
  }

  int balance(AppData d, String who) => balanceOf(d.txs, who);
}

/// A tiny real picture.
final dot = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

const aarav = Account(uid: 'A', name: 'Aarav', email: 'aarav@example.com');
const meera = Account(uid: 'B', name: 'Meera', email: 'meera@example.com');
final testSession = Session(account: aarav, accounts: FakeAccounts(), signOut: () async {}, delete: () async {});

/// Accounts that do what the test says.
class FakeAccounts implements Accounts {
  FakeAccounts([this.now]);
  Account? now;
  Account next = aarav;
  var result = SignInResult.ok, sent = true, signOutFails = false;
  final _changes = StreamController<Account?>.broadcast();

  @override
  Stream<Account?> get current async* {
    yield now;
    yield* _changes.stream;
  }

  @override
  List<String> get testNames => const [];
  @override
  Future<SignInResult> signIn([String? testName]) async {
    if (result == SignInResult.ok) _changes.add(now = next);
    return result;
  }

  /// What was last said about whose device this is.
  bool? own;
  @override
  Future<void> ownDevice(bool own) async => this.own = own;

  var confirmed = SignInResult.ok, deleteFails = false, deleted = 0;
  @override
  Future<SignInResult> confirm() async => confirmed;
  @override
  Future<void> delete() async {
    if (deleteFails) throw Exception('no');
    deleted++;
    _changes.add(now = null);
  }

  @override
  Future<bool> allSent() async => sent;
  @override
  Future<void> signOut() async {
    if (signOutFails) throw Exception('no');
    _changes.add(now = null);
  }
}

/// Records the server has not confirmed yet.
class StaleData extends AppData {
  StaleData(super.db, super.uid);
  var stale = true;
  @override
  bool fromCache(SnapshotMetadata m) => stale;
}

/// A phone that does what the test says and remembers what it was asked.
class FakeDevice implements Device {
  ({String name, String phone})? contact;
  var contactFails = false, picks = 0;

  /// Holds the contact picker open until completed.
  Completer<void>? picking;
  var missing = <Channel>{};
  final chats = <(Channel, String, String)>[];
  var auth = AuthResult.ok;
  var prompts = 0, settingsOpened = 0, leftApp = 0;
  bool? previewHidden;
  LockSetting? saved;

  /// What other apps have shared, and what is readable in each picture.
  final shared = <Shared>[];
  final pictures = <String, List<ReceiptLine>>{};

  /// Holds the text reader until completed.
  Completer<void>? reading;

  /// Runs while the phone's own prompt or picker covers the app.
  void Function()? whileAway;

  @override
  Future<({String name, String phone})?> pickContact() async {
    picks++;
    await picking?.future;
    whileAway?.call();
    if (contactFails) throw Exception('unreadable');
    return contact;
  }

  @override
  Future<bool> openChat(Channel channel, String number, String message) async {
    if (missing.contains(channel)) return false;
    chats.add((channel, number, message));
    return true;
  }

  /// Web links the app asked to open.
  final links = <String>[];
  var linkFails = false;
  @override
  Future<bool> openLink(String link) async {
    if (!linkFails) links.add(link);
    return !linkFails;
  }

  var shares = 0, shareFails = false;
  @override
  Future<bool> shareApp() async {
    shares++;
    return !shareFails;
  }

  @override
  Future<AuthResult> authenticate(String reason) async {
    prompts++;
    whileAway?.call();
    return auth;
  }

  /// What the picture chooser returns. Null when the user backs out.
  Uint8List? picked;
  var pickFails = false;
  @override
  Future<Uint8List?> pickPicture() async {
    whileAway?.call();
    if (pickFails) throw Exception('unreadable');
    return picked;
  }

  @override
  Future<bool> hasShared() async => shared.isNotEmpty || asked != null;
  @override
  Future<Shared?> takeShared() async => shared.isEmpty ? null : shared.removeAt(0);
  @override
  Future<List<ReceiptLine>> readPicture(String path) async {
    await reading?.future;
    return pictures.remove(path) ?? const [];
  }

  /// Says whether another app has come in front, as recent apps does.
  late void Function(bool front) front;
  @override
  void watchFront(void Function(bool front) changed) => front = changed;

  @override
  Future<void> hidePreview(bool hide) async => previewHidden = hide;
  @override
  Future<void> leaveApp() async => leftApp++;
  @override
  Future<void> openSecuritySettings() async => settingsOpened++;
  @override
  var inBrowser = false;

  @override
  var homeScreen = AddHome.no;
  var homeTipClosed = false, addedToHome = 0;
  @override
  Future<bool> readHomeTipClosed() async => homeTipClosed;
  @override
  Future<void> closeHomeTip() async => homeTipClosed = true;
  @override
  void addToHomeScreen() => addedToHome++;

  /// What the website keeps about its passcode.
  String? code;
  @override
  Future<String?> readCode() async => code;
  @override
  Future<void> writeCode(String? c) async => code = c;
  @override
  Future<String> hashOf(String code, String salt) async => '${'$salt/$code'.hashCode}';

  final copies = <(String, String)>[];
  var copyFails = false;
  @override
  Future<bool> saveCopy(String name, Uint8List bytes) async {
    if (!copyFails) copies.add((name, utf8.decode(bytes, allowMalformed: true)));
    return !copyFails;
  }

  String? newest = appVersion;
  @override
  Future<String?> newestVersion() async => newest;
  String? putOff;
  @override
  Future<String?> updateOn(String day) async => putOff == day ? null : newest;
  @override
  Future<void> updateLater(String day) async => putOff = day;

  /// What a Home Screen widget was tapped for, and what the widgets show.
  String? asked;
  @override
  Future<String?> takeAsked() async {
    final a = asked;
    asked = null;
    return a;
  }

  Map<String, Object>? widgets;
  @override
  Future<void> showWidgets(Map<String, Object> facts) async => widgets = facts;
  var widgetsHide = false;
  @override
  Future<bool> readWidgetsHidden() async => widgetsHide;
  @override
  Future<void> writeWidgetsHidden(bool hidden) async => widgetsHide = hidden;

  /// When to tell about subscriptions, and the notifications still to come.
  Remind kept = noRemind;
  @override
  Future<Remind> readRemind() async => kept;
  @override
  Future<void> writeRemind(Remind r) async => kept = r;
  var notify = true;
  @override
  Future<bool> mayNotify() async => notify;
  List<Map<String, Object>>? reminders;
  @override
  Future<void> keepReminders(List<Map<String, Object>> list) async => reminders = list;

  var swipe = true;
  @override
  Future<bool> readSwipe() async => swipe;
  @override
  Future<void> writeSwipe(bool on) async => swipe = on;

  var look = Appearance.light;
  @override
  Future<Appearance> readAppearance() async => look;
  @override
  Future<void> writeAppearance(Appearance a) async => look = a;

  var amountsHidden = false;
  @override
  Future<bool> readHidden() async => amountsHidden;
  @override
  Future<void> writeHidden(bool hidden) async => amountsHidden = hidden;
  @override
  Future<LockSetting> readLock() async => saved ?? const LockSetting();
  @override
  Future<void> writeLock(LockSetting s) async => saved = s;
}
