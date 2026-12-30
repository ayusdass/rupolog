import 'package:expensetracker/device.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/store.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

const first = 'Hi Rahul, ₹600 is still due from the amount I lent you on 5 Dec. Could you please send it back when you can?';

void main() {
  Future<AppData> open(WidgetTester t, String who, {FakeDevice? device, String upi = ''}) async {
    final d = await pumpApp(t, device: device);
    if (upi.isNotEmpty) d.saveUpi(upi);
    await t.pumpAndSettle();
    await t.tab('People');
    await t.tapOn(who);
    await t.tapOn('Remind');
    return d;
  }

  String message(WidgetTester t) =>
      t.widget<EditableText>(find.descendant(of: find.bySemanticsLabel(RegExp('^Message')), matching: find.byType(EditableText)).first).controller.text;

  testWidgets('opens WhatsApp with the chat and message, and never says it was sent', (t) async {
    final device = FakeDevice();
    await open(t, 'Rahul', device: device);
    expect(message(t), '$first Thanks!');
    await t.fill('Message', 'Hello Rahul!');
    await t.tapOn('WhatsApp');
    expect(device.chats, [(Channel.whatsApp, '+919855501001', 'Hello Rahul!')]);
    expect(find.text('Press Send in WhatsApp when you are ready.'), findsOneWidget);
    expect(find.textContaining('sent'), findsNothing);
  });

  testWidgets('choosing one of two loans uses its date and what is left', (t) async {
    await open(t, 'Kabir');
    expect(message(t), contains('₹900 is still due in total'));
    await t.tapOn('Given on 2 Dec');
    expect(message(t), contains('₹400 is still due from the amount I lent you on 2 Dec.'));
    await t.tapOn('Given on 20 Nov');
    expect(message(t), contains('₹500 is still due from the amount I lent you on 20 Nov.'));
    await t.tapOn('Everything');
    expect(message(t), contains('₹900 is still due in total'));
  });

  testWidgets('borrowing back lowers what is asked for', (t) async {
    await pumpApp(
      t,
      txs: const [
        Tx(id: '1', type: TxType.lent, paise: 100000, date: '2026-12-01', personId: 'rahul', createdAt: 1),
        Tx(id: '2', type: TxType.borrowed, paise: 40000, date: '2026-12-02', personId: 'rahul', createdAt: 2),
      ],
    );
    await t.tab('People');
    await t.tapOn('Rahul');
    await t.tapOn('Remind');
    expect(message(t), contains('₹600 is still due from the amount I lent you on 1 Dec.'));
  });

  testWidgets('no reminder for someone I owe, or who is settled', (t) async {
    await pumpApp(t);
    await t.tab('People');
    for (final who in ['Priya', 'Neha']) {
      await t.tapOn(who);
      expect(t.widget<PillButton>(find.widgetWithText(PillButton, 'Remind')).onTap, isNull, reason: who);
      await t.tapLabel('Back');
    }
  });

  testWidgets('asks for a missing number and keeps it', (t) async {
    final device = FakeDevice(), d = await open(t, 'Kabir', device: device);
    await t.tapOn('SMS');
    expect(find.text('Enter a phone number with at least 10 digits.'), findsOneWidget);
    expect(device.chats, isEmpty);
    await t.fill('Kabir’s phone number', '98555 01003');
    await t.tapOn('SMS');
    expect(device.chats.single.$1, Channel.sms);
    expect(device.chats.single.$2, '+919855501003');
    expect(d.person('kabir')!.phone, '98555 01003');
  });

  testWidgets('when WhatsApp is missing, SMS and Copy are still there', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied = (c.arguments as Map)['text'] as String;
      return null;
    });
    final device = FakeDevice()..missing = {Channel.whatsApp};
    await open(t, 'Rahul', device: device);
    await t.tapOn('WhatsApp');
    expect(find.text('WhatsApp could not be opened. Try SMS, or copy the message.'), findsOneWidget);
    await t.tapOn('Copy message');
    expect(copied, '$first Thanks!');
    expect(find.text('Message copied'), findsOneWidget);
  });

  testWidgets('the UPI ID can be added from here and switched off', (t) async {
    final d = await open(t, 'Rahul');
    await t.fill('Message', '$first Thanks!'.replaceFirst('Hi', 'Hello'));
    await t.tapOn('Add my UPI ID');
    await t.fill('UPI ID', 'bad id');
    await t.tapOn(find.widgetWithText(PillButton, 'Save'));
    expect(find.text('Enter a UPI ID like name@bank.'), findsOneWidget);
    await t.fill('UPI ID', ' aarav@examplebank ');
    await t.tapOn(find.widgetWithText(PillButton, 'Save'));
    expect(d.upi, 'aarav@examplebank');
    expect(message(t), startsWith('Hello Rahul'));
    expect(message(t), endsWith('You can pay me on UPI at aarav@examplebank. Thanks!'));
    await t.tapOn('Include my UPI ID');
    expect(message(t), isNot(contains('UPI')));
    expect(message(t), startsWith('Hello Rahul'));
  });

  testWidgets('Account sets and removes the UPI ID, and keeps the budget', (t) async {
    final d = await pumpApp(t, budget: 1500000);
    await t.tapLabel('Account and settings');
    await t.tapOn('My UPI ID');
    await t.fill('UPI ID', 'aarav@examplebank');
    await t.tapOn(find.widgetWithText(PillButton, 'Save'));
    expect((d.upi, d.budget), ('aarav@examplebank', 1500000));
    expect(find.text('aarav@examplebank'), findsOneWidget);
    d.saveBudget(0);
    await t.pumpAndSettle();
    expect(d.upi, 'aarav@examplebank');
    await t.tapOn('My UPI ID');
    await t.tapOn('Remove');
    expect(d.upi, '');
  });

  testWidgets('Account, reminders and contacts fit a small phone with large text', (t) async {
    const name = 'Venkatanarasimharajuvaripeta Subrahmanyam Chandrasekharan Rao';
    final d = await pumpApp(
      t,
      size: const Size(360, 640),
      textScale: 2,
      people: const [Person(id: 'x', name: name)],
      txs: const [
        Tx(id: '1', type: TxType.lent, paise: 99999999900, date: '2026-11-01', personId: 'x', createdAt: 1),
        Tx(id: '2', type: TxType.lent, paise: 99999999900, date: '2026-12-01', personId: 'x', createdAt: 2),
      ],
    );
    d.saveUpi('a.very.long.upi.name.that.goes.on.and.on@examplebank');
    await t.pumpAndSettle();
    await t.tapLabel('Account and settings');
    expect(t.takeException(), isNull, reason: 'Account');
    await t.tapOn('App Lock');
    expect(t.takeException(), isNull, reason: 'lock on');
    await t.tapLabel('Back');
    await t.tab('People');
    await t.tapOn(find.text(name));
    expect(t.takeException(), isNull, reason: 'contact');
    await t.tapLabel('Edit contact');
    expect(t.takeException(), isNull, reason: 'edit contact');
    await t.tapOn('Cancel');
    await t.tapOn('Remind');
    expect(t.takeException(), isNull, reason: 'remind');
  });

  testWidgets('a number from another country needs its code', (t) async {
    final device = FakeDevice();
    await open(t, 'Kabir', device: device);
    await t.fill('Kabir’s phone number', '447911123456');
    await t.tapOn('SMS');
    expect(find.text('Start with + and the country code for numbers outside India.'), findsOneWidget);
    await t.fill('Kabir’s phone number', '+447911123456');
    await t.tapOn('SMS');
    expect(device.chats.single.$2, '+447911123456');
  });
}
