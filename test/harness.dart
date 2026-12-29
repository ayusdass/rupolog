import 'dart:async';

import 'package:expensetracker/app.dart';
import 'package:expensetracker/device.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/receipt.dart';
import 'package:expensetracker/store.dart';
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
  await t.pumpWidget(ExpenseApp(data: data, today: today ?? () => sample.today, device: phone, lock: lock ?? AppLock(phone, const LockSetting())));
  await t.pumpAndSettle();
  return data;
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

  @override
  Future<AuthResult> authenticate(String reason) async {
    prompts++;
    whileAway?.call();
    return auth;
  }

  @override
  Future<bool> hasShared() async => shared.isNotEmpty;
  @override
  Future<Shared?> takeShared() async => shared.isEmpty ? null : shared.removeAt(0);
  @override
  Future<List<ReceiptLine>> readPicture(String path) async {
    await reading?.future;
    return pictures.remove(path) ?? const [];
  }

  @override
  Future<void> hidePreview(bool hide) async => previewHidden = hide;
  @override
  Future<void> leaveApp() async => leftApp++;
  @override
  Future<void> openSecuritySettings() async => settingsOpened++;
  @override
  Future<LockSetting> readLock() async => saved ?? const LockSetting();
  @override
  Future<void> writeLock(LockSetting s) async => saved = s;
}
