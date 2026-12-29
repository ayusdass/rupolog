import 'package:expensetracker/app.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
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
  await t.pumpWidget(ExpenseApp(data: data, today: today ?? () => sample.today));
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
