import 'dart:async';

import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/screens/common.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';
import '../sample.dart';

void main() {
  testWidgets('someone with a number can be called, from the phone’s own dialer', (t) async {
    final phone = FakeDevice();
    await pumpApp(
      t,
      device: phone,
      people: [
        ...samplePeople.where((p) => p.id != 'rahul'),
        const Person(id: 'rahul', name: 'Rahul', phone: '+91 (98555) 01-001'),
      ],
    );
    await t.tab('People');
    await t.tapOn('Kabir');
    await t.tapOn('Call'); // gray, as there is no number yet
    expect(phone.links, isEmpty);
    expect(find.text('No number added. Tap the pencil to add one.'), findsOneWidget);
    expect(find.text('Save'), findsNothing, reason: 'no form opens by itself');
    await t.tapLabel('Back');
    await t.tapOn('Rahul');
    await t.tapOn('Call');
    expect(phone.links, ['tel:+919855501001']);
    phone.linkFails = true;
    await t.tapOn('Call');
    expect(find.text('No phone app opened. The number is +91 (98555) 01-001.'), findsOneWidget);
  });

  testWidgets('a computer has nothing to call with', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await pumpApp(t, device: FakeDevice()..inBrowser = true);
      await t.tapOn(find.text('People').last);
      await t.tapOn('Rahul');
      expect(find.text('Remind'), findsOneWidget);
      expect(find.text('Call'), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('People lists everyone, settled or not', (t) async {
    await pumpApp(t);
    await t.tab('People');
    for (final s in ['Rahul', 'Priya', 'Kabir', 'Neha', '+₹600', 'Settled', '₹0']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
  });

  testWidgets('a loan leads to that person’s account, a purchase to nobody’s', (t) async {
    await pumpApp(t);
    await t.tab('Activity');
    await t.tapOn('Book Nook');
    expect(find.textContaining('’s account'), findsNothing);
    await t.tapLabel('Back');
    await t.tapOn('Priya');
    expect(find.text('You owe ₹250'), findsOneWidget);
    await t.tapOn('Open Priya’s account');
    expect(find.text('Record payment'), findsOneWidget);
    expect(find.text('You owe Priya'), findsOneWidget);
    await t.tapLabel('Back');
    expect(find.text('Open Priya’s account'), findsOneWidget, reason: 'back to the transaction');
  });

  testWidgets('two people with one name can be told apart', (t) async {
    await pumpApp(
      t,
      people: [
        ...samplePeople,
        const Person(id: 'r2', name: 'Rahul', phone: '98555 02004'),
      ],
    );
    await t.tab('People');
    expect(find.text('Number ending 1001'), findsOneWidget);
    expect(find.text('Number ending 2004'), findsOneWidget);
    expect(find.text('+₹600'), findsOneWidget);
  });

  testWidgets('adding a person needs a name and refuses letters in the number', (t) async {
    final d = await pumpApp(t, people: []);
    await t.tab('People');
    await t.tapLabel('Add person');
    await t.tapOn(find.widgetWithText(PillButton, 'Add person'));
    expect(find.text('Enter a name.'), findsOneWidget);
    await t.fill('Name', 'Anita');
    await t.fill('Phone number (optional)', '98a');
    expect(find.text('Only numbers are allowed.'), findsOneWidget);
    await t.fill('Phone number (optional)', '+91 98555 01009');
    expect(find.text('Only numbers are allowed.'), findsNothing);
    await t.tapOn(find.widgetWithText(PillButton, 'Add person'));
    expect((d.people.single.name, d.people.single.phone), ('Anita', '+91 98555 01009'));
  });

  testWidgets('a contact shows the balance, history and the right repayment', (t) async {
    await pumpApp(t);
    await t.tab('People');
    await t.tapOn('Rahul');
    for (final s in ['Rahul owes you', '+₹600', 'Gave loan', '5 Dec', '−₹1,000']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    await t.tapOn('Record payment');
    expect(t.widget<OptionRow>(find.widgetWithText(OptionRow, 'Got back')).selected, isTrue);
    await t.tapLabel('Back');
    await t.tapLabel('Back');
    await t.tapOn('Priya');
    expect(find.text('You owe Priya'), findsOneWidget);
    await t.tapOn('Record payment');
    expect(t.widget<OptionRow>(find.widgetWithText(OptionRow, 'Paid back')).selected, isTrue);
  });

  testWidgets('no payment to record once settled', (t) async {
    await pumpApp(t);
    await t.tab('People');
    await t.tapOn('Neha');
    expect(t.widget<PillButton>(find.widgetWithText(PillButton, 'Record payment')).onTap, isNull);
  });

  testWidgets('only settled people can be archived, and they can come back', (t) async {
    final d = await pumpApp(t);
    await t.tab('People');
    await t.tapOn('Rahul');
    await t.tapLabel('Edit contact');
    expect(t.widget<PillButton>(find.widgetWithText(PillButton, 'Archive')).onTap, isNull);
    await t.tapOn('Cancel');
    await t.tapLabel('Back');
    await t.tapOn('Neha');
    await t.tapLabel('Edit contact');
    await t.tapOn('Archive');
    expect(d.person('neha')!.archived, isTrue);
    expect(find.text('Archived'), findsWidgets);
    await t.tapOn('Neha');
    await t.tapOn('Restore from archive');
    expect(d.person('neha')!.archived, isFalse);
  });

  testWidgets('renaming keeps the same person and balance', (t) async {
    final d = await pumpApp(t);
    await t.tab('People');
    await t.tapOn('Rahul');
    await t.tapLabel('Edit contact');
    await t.fill('Name', 'Rahul Sen');
    await t.tapOn('Save');
    expect(d.person('rahul')!.name, 'Rahul Sen');
    expect(find.text('Rahul Sen owes you'), findsOneWidget);
  });

  testWidgets('renaming an archived person keeps their page open', (t) async {
    final d = await pumpApp(
      t,
      people: const [Person(id: 'neha', name: 'Neha', archived: true)],
      txs: [],
    );
    await t.tab('People');
    await t.tapOn('Neha');
    await t.tapLabel('Edit contact');
    await t.fill('Name', 'Neha S');
    await t.tapOn('Save');
    expect(find.text('Restore from archive'), findsOneWidget);
    expect((d.person('neha')!.name, d.person('neha')!.archived), ('Neha S', true));
  });

  testWidgets('a phone contact fills the form to check before saving', (t) async {
    final device = FakeDevice()..contact = (name: 'Ananya Rao', phone: '(98555) 02001');
    final d = await pumpApp(t, people: [], device: device);
    await t.tab('People');
    await t.tapLabel('Add person');
    await t.tapOn('Choose from phone contacts');
    expect(find.text('Ananya Rao'), findsOneWidget);
    expect(d.people, isEmpty);
    await t.tapOn(find.widgetWithText(PillButton, 'Add person'));
    expect((d.people.single.name, d.people.single.phone), ('Ananya Rao', '98555 02001'));
  });

  testWidgets('backing out of contacts keeps what was typed, and trouble is explained', (t) async {
    final device = FakeDevice();
    await pumpApp(t, people: [], device: device);
    await t.tab('People');
    await t.tapLabel('Add person');
    await t.fill('Name', 'Dev');
    await t.tapOn('Choose from phone contacts');
    expect(find.text('Dev'), findsOneWidget);
    expect(find.text('No contact came back. If you picked someone, please try once more.'), findsOneWidget);
    device.contactFails = true;
    await t.tapOn('Choose from phone contacts');
    expect(find.text('That contact could not be read. Type the name instead.'), findsOneWidget);
    device
      ..contactFails = false
      ..contact = (name: 'Sana', phone: '');
    await t.tapOn('Choose from phone contacts');
    expect(find.textContaining('came back'), findsNothing);
    expect(find.text('Sana'), findsOneWidget);
    await t.fill('Name', 'Dev');
    expect(find.text('Dev'), findsOneWidget);
  });

  testWidgets('a double tap opens the contact picker once', (t) async {
    final device = FakeDevice()
      ..picking = Completer()
      ..contact = (name: 'Tom', phone: '+44 (0)20 7946 0958');
    await pumpApp(t, people: [], device: device);
    await t.tab('People');
    await t.tapLabel('Add person');
    await t.tapOn('Choose from phone contacts');
    await t.tapOn('Choose from phone contacts');
    expect(device.picks, 1);
    device.picking!.complete();
    await t.pumpAndSettle();
    expect(find.text('+44 20 7946 0958'), findsOneWidget);
  });

  test('each person has a readable colour that stays the same', () {
    final used = {
      for (final n in ['Rahul', 'Priya', 'Kabir', 'Neha']) personTint(n),
    };
    expect(used, hasLength(4));
    expect(personTint(' rahul'), personTint('Rahul'));
    expect(() => personTint(''), returnsNormally);
    for (final (:color, :back) in personTints) {
      final a = back.computeLuminance(), b = color.computeLuminance();
      expect((a + .05) / (b + .05), greaterThan(4.5), reason: '$color on $back');
    }
  });

  testWidgets('People shows those colours, and the own picture stays mint', (t) async {
    await pumpApp(t);
    expect(t.widget<Avatar>(find.byType(Avatar)).tint, mintTint);
    await t.tab('People');
    final shown = {for (final a in t.widgetList<Avatar>(find.descendant(of: find.byType(PersonRow), matching: find.byType(Avatar)))) a.tint};
    expect(shown.length, greaterThan(1));
  });
}
