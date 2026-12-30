import 'dart:async';

import 'package:expensetracker/device.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/look.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';
import '../receipts.dart';
import '../sample.dart' as sample;

const mart = 'Paid to Fresh Mart\n₹600\n12 Dec 2026\nRef 482190';
const cafe = 'Paid to New Cafe\n7250\n20 Dec 2026\nRef 551203';
const doubt = 'Check the amount. The ₹ sign was not clear, so a digit may be wrong.';

void main() {
  late FakeDevice phone;
  setUp(() => phone = FakeDevice());

  /// Another app shares something and this one comes to the front.
  Future<void> share(WidgetTester t, String text, {String? picture}) async {
    phone.shared.add((text: text, picture: picture));
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pumpAndSettle();
  }

  String field(WidgetTester t, String label) =>
      t.widget<EditableText>(find.descendant(of: find.bySemanticsLabel(RegExp('^$label')).last, matching: find.byType(EditableText))).controller.text;
  bool chosen(WidgetTester t, String type) => t.widget<OptionRow>(find.widgetWithText(OptionRow, type)).selected;

  testWidgets('a clear receipt fills the form and saves once', (t) async {
    final d = await pumpApp(t, device: phone), before = d.txs.length;
    await share(t, mart);
    expect(find.text('Add expense'), findsOneWidget);
    expect(find.text('Imported from receipt'), findsOneWidget);
    expect((field(t, 'Paid to'), field(t, 'Amount in rupees')), ('Fresh Mart', '600'));
    expect(find.text('12 Dec'), findsOneWidget);
    expect(find.text(doubt), findsNothing);
    expect(d.txs.length, before, reason: 'nothing is saved until asked');
    await t.fill('Note', 'Rice');
    await t.tapOn('Save expense');
    final x = d.txs.firstWhere((x) => x.merchant == 'Fresh Mart');
    expect(
      (d.txs.length, x.type, x.paise, x.date, x.note, x.imported, x.reference),
      (before + 1, TxType.personal, 60000, '2026-12-12', 'Rice', true, '482190'),
    );
    await t.tab('Activity');
    await t.tapOn('Fresh Mart');
    expect(find.text('Imported from receipt'), findsOneWidget);
    // Correcting it later keeps where it came from.
    await t.tapOn('Edit');
    await t.fill('Amount in rupees', '650');
    await t.tapOn('Save expense');
    final y = d.txs.firstWhere((x) => x.merchant == 'Fresh Mart');
    expect((y.paise, y.imported, y.reference, d.txs.length), (65000, true, '482190', before + 1));
  });

  testWidgets('a shared picture is read, also when it opened the app', (t) async {
    phone.shared.add((text: '', picture: '/p'));
    phone.pictures['/p'] = paytmPaid;
    await pumpApp(t, device: phone);
    expect((field(t, 'Paid to'), field(t, 'Amount in rupees')), ('Meera Stores', '236'));
    expect(phone.pictures, isEmpty);
  });

  testWidgets('says it is reading, and can be left', (t) async {
    await pumpApp(t, device: phone);
    phone.reading = Completer();
    phone.shared.add((text: '', picture: '/p'));
    phone.pictures['/p'] = paytmPaid;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Reading the receipt…'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pump(const Duration(seconds: 1));
    phone.reading!.complete();
    await t.pumpAndSettle();
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Imported from receipt'), findsNothing);
  });

  testWidgets('a doubtful amount must be confirmed before saving', (t) async {
    final d = await pumpApp(t, device: phone), before = d.txs.length;
    await share(t, cafe);
    expect(find.text(doubt), findsOneWidget);
    expect(field(t, 'Amount in rupees'), '250', reason: 'the likelier reading');
    Color? shown() => t.widget<EditableText>(find.descendant(of: find.bySemanticsLabel('Amount in rupees'), matching: find.byType(EditableText))).style.color;
    expect(shown(), red);
    await t.tapOn('Save expense');
    expect(find.text('Check the amount above before saving.'), findsOneWidget);
    expect(d.txs.length, before);
    await t.tapOn('It is ₹7,250');
    expect(find.text(doubt), findsNothing);
    expect(shown(), navy);
    await t.tapOn('Save expense');
    expect(d.txs.firstWhere((x) => x.merchant == 'New Cafe').paise, 725000);
  });

  testWidgets('typing the amount also settles it', (t) async {
    final d = await pumpApp(t, device: phone);
    await share(t, cafe);
    await t.fill('Amount in rupees', '275');
    expect(find.text(doubt), findsNothing);
    await t.tapOn('Save expense');
    expect(d.txs.firstWhere((x) => x.merchant == 'New Cafe').paise, 27500);
  });

  testWidgets('two amounts on one receipt are both offered', (t) async {
    await pumpApp(t, device: phone);
    await share(t, 'Bill ₹300\nPaid ₹240 to Fresh Mart');
    expect(find.text('Check the amount. The receipt shows more than one.'), findsOneWidget);
    expect(find.text('It is ₹240'), findsOneWidget);
    expect(find.text('It is ₹300'), findsOneWidget);
  });

  testWidgets('asks only for what could not be read', (t) async {
    final d = await pumpApp(t, device: phone), before = d.txs.length;
    await share(t, 'https://example.com/r/500');
    expect(find.text('Could not read the amount or who you paid or the date. Please fill it in.'), findsOneWidget);
    await t.tapOn('Save expense');
    expect(find.text('Enter an amount above ₹0.'), findsOneWidget);
    expect(d.txs.length, before);
    await t.fill('Amount in rupees', '40');
    await t.tapOn('Save expense');
    expect(d.txs.length, before + 1);
    await share(t, 'Paid to Fresh Mart\n₹85');
    expect(find.text('Could not read the date. Please fill it in.'), findsOneWidget);
    await t.tapLabel('Back');
    await t.tapOn('Leave');
    await share(t, '', picture: '/gone');
    expect(find.text('Could not read the amount or who you paid or the date. Please fill it in.'), findsOneWidget);
  });

  testWidgets('money from someone who owes you suggests a repayment', (t) async {
    final d = await pumpApp(t, device: phone);
    await share(t, 'Received from rahul\n₹200\n22 Dec 2026\nRef 610044');
    expect(find.text('Add money received'), findsOneWidget);
    expect(chosen(t, 'Got back'), isTrue);
    await t.tapOn('Save');
    expect(t.balance(d, 'rahul'), 40000);
  });

  testWidgets('paying someone you know leaves the type to you', (t) async {
    final d = await pumpApp(t, device: phone), before = d.txs.length;
    await share(t, 'Paid to Rahul\n₹300\n22 Dec 2026');
    expect(
      [
        for (final s in ['Personal', 'Gave loan', 'Paid back']) chosen(t, s),
      ],
      [false, false, false],
    );
    expect(field(t, 'Paid to'), 'Rahul');
    await t.tapOn('Save');
    expect(find.text('Choose a payment type.'), findsOneWidget);
    expect(d.txs.length, before);
    await t.tapOn('Gave loan');
    await t.tapOn('Save');
    expect(t.balance(d, 'rahul'), 90000);
  });

  testWidgets('money from a stranger asks who it was', (t) async {
    final d = await pumpApp(t, device: phone), before = d.txs.length;
    await share(t, 'Received from Tara Rao\n₹200\n22 Dec 2026');
    expect(field(t, 'Received from'), 'Tara Rao');
    await t.tapOn('Took loan');
    expect(find.text('The receipt says Tara Rao'), findsOneWidget);
    await t.tapOn('Save');
    expect(find.text('Choose a person.'), findsOneWidget);
    expect(d.txs.length, before);
  });

  testWidgets('does not guess between two people of one name, or an archived one', (t) async {
    await pumpApp(
      t,
      device: phone,
      people: const [
        ...sample.samplePeople,
        Person(id: 'r2', name: 'Rahul'),
        Person(id: 'old', name: 'Vikram', archived: true),
      ],
    );
    for (final name in ['Rahul', 'Vikram']) {
      await share(t, 'Paid to $name\n₹300\n22 Dec 2026');
      expect(chosen(t, 'Personal'), isTrue, reason: name);
      await t.tapOn('Gave loan');
      expect(find.text('Choose person'), findsOneWidget, reason: name);
      await t.tapLabel('Back');
      await t.tapOn('Leave');
    }
  });

  testWidgets('payments that did not happen are not added', (t) async {
    final d = await pumpApp(t, device: phone), before = d.txs.length;
    for (final (text, title) in [
      ('Payment failed\nPaid to Fresh Mart\n₹850', 'This payment failed'),
      ('Payment pending\nPaid to Fresh Mart\n₹850', 'This payment is still pending'),
      ('Setup Successfully\n₹909', 'This only sets up a payment'),
    ]) {
      await share(t, text);
      expect(find.text(title), findsOneWidget);
      expect(find.text('Imported from receipt'), findsNothing);
      await t.tapOn('OK');
      expect(find.text('Overview'), findsOneWidget);
    }
    expect(d.txs.length, before);
  });

  testWidgets('a finished payment that mentions trouble says so', (t) async {
    await pumpApp(t, device: phone);
    await share(t, 'Paid ₹500 to Fresh Mart. Cashback pending');
    expect(find.text('This receipt mentions something pending or failed. Check that the money was really paid before saving.'), findsOneWidget);
    expect(field(t, 'Amount in rupees'), '500');
  });

  testWidgets('warns about the same receipt, and can still save it', (t) async {
    final d = await pumpApp(t, device: phone), before = d.txs.length;
    await share(t, mart);
    await t.tapOn('Save expense');
    await share(t, mart);
    // The number gives it away even when other details are corrected.
    await t.fill('Amount in rupees', '601');
    await t.tapOn('Save expense');
    expect(find.text('You may have saved this already'), findsOneWidget);
    await t.tapOn('Go back');
    expect(d.txs.length, before + 1);
    await t.tapOn('Save expense');
    await t.tapOn('Save as a separate payment');
    expect(d.txs.length, before + 2);
  });

  testWidgets('leaving an imported form asks first and keeps nothing', (t) async {
    final d = await pumpApp(t, device: phone), before = d.txs.length;
    await share(t, mart);
    await t.tapLabel('Back');
    await t.tapOn('Leave');
    expect(find.text('Overview'), findsOneWidget);
    expect(d.txs.length, before);
  });

  testWidgets('a form being filled in is still there afterwards', (t) async {
    await pumpApp(t, device: phone);
    await t.add();
    await t.fill('Amount in rupees', '321');
    await share(t, mart);
    expect(field(t, 'Amount in rupees'), '600');
    await t.tapOn('Save expense');
    expect(field(t, 'Amount in rupees'), '321');
    expect(find.text('Imported from receipt'), findsNothing);
  });

  testWidgets('while locked it waits, shows no details, and then opens', (t) async {
    phone.shared.add((text: mart, picture: null));
    final lock = AppLock(phone, const LockSetting(on: true));
    phone.auth = AuthResult.cancelled;
    await pumpApp(t, device: phone, lock: lock);
    expect(find.text('A shared payment is waiting. Unlock to see it.'), findsOneWidget);
    expect(find.textContaining('Fresh Mart', skipOffstage: false), findsNothing);
    expect(phone.shared, hasLength(1), reason: 'left with the phone, which keeps it if the app is stopped');
    await t.tapOn('Unlock');
    expect(find.text('Locked'), findsOneWidget);
    phone.auth = AuthResult.ok;
    await t.tapOn('Unlock');
    expect(find.text('Imported from receipt'), findsOneWidget);
    expect(field(t, 'Paid to'), 'Fresh Mart');
    // Shared again: the app was left, so it locks first.
    phone.auth = AuthResult.cancelled;
    await share(t, cafe);
    expect(find.text('A shared payment is waiting. Unlock to see it.'), findsOneWidget);
    phone.auth = AuthResult.ok;
    await t.tapOn('Unlock');
    expect(field(t, 'Paid to'), 'New Cafe');
  });

  testWidgets('fits a small screen with very large text', (t) async {
    await pumpApp(t, device: phone, size: const Size(320, 640), textScale: 2);
    await share(t, cafe);
    expect(find.text(doubt), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
