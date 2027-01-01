import 'package:expensetracker/look.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  tearDown(() => appearance.value = Appearance.light);
  double ratio(Color a, Color b) {
    final l = [a.computeLuminance(), b.computeLuminance()]..sort();
    return (l[1] + .05) / (l[0] + .05);
  }

  Color inkOf(WidgetTester t, String text) => t.widget<Text>(find.text(text).last).style!.color!;

  testWidgets('is light until Dark is chosen, which changes the open and the covered screens', (t) async {
    final phone = FakeDevice();
    await pumpApp(t, device: phone);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await t.pumpAndSettle();
    expect(dark, isFalse, reason: 'a dark phone alone changes nothing');
    await t.tapLabel('Account and settings');
    await t.tapOn('Dark');
    expect((dark, phone.look), (true, Appearance.dark));
    expect(inkOf(t, 'Settings'), const Color(0xFFFFFFFF));
    await t.tapLabel('Back');
    expect(inkOf(t, 'Recent transactions'), const Color(0xFFFFFFFF));
    await t.tapLabel('Account and settings');
    await t.tapOn('Light');
    expect((dark, phone.look), (false, Appearance.light));
  });

  testWidgets('can follow the phone, also while the app is open', (t) async {
    await pumpApp(t, device: FakeDevice()..look = Appearance.same);
    expect(dark, isFalse);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await t.pumpAndSettle();
    expect(inkOf(t, 'Recent transactions'), const Color(0xFFFFFFFF));
  });

  testWidgets('says device, not phone, on the website', (t) async {
    await pumpApp(t, device: FakeDevice()..inBrowser = true);
    await t.tapLabel('Account and settings');
    expect(find.text('Same as device'), findsOneWidget);
    expect(find.text('Same as phone'), findsNothing);
  });

  test('every ink reads well on what is behind it, light and dark', () {
    for (final a in [Appearance.light, Appearance.dark]) {
      appearance.value = a;
      for (final back in [paper, sheetPaper, if (dark) const Color(0xFF000000)]) {
        for (final (name, ink) in [('navy', navy), ('soft', inkSoft), ('muted', muted), ('hint', hintInk), ('teal', teal), ('red', red)]) {
          expect(ratio(ink, back), greaterThanOrEqualTo(4.5), reason: '${a.name} $name');
        }
      }
      for (final t in personTints) {
        expect(ratio(t.color, t.back), greaterThanOrEqualTo(4.5), reason: '${a.name} ${t.color}');
      }
      for (final t in [lentTint, repaidTint, borrowedTint, gotBackTint]) {
        expect(ratio(t.color, t.back), greaterThanOrEqualTo(3), reason: 'an icon: ${a.name} ${t.color}');
      }
      expect(ratio(red, redPaper), greaterThanOrEqualTo(4.5));
      for (final f in [fill, redFill]) {
        expect(ratio(const Color(0xFFFFFFFF), f), greaterThanOrEqualTo(4.5));
      }
      expect(ratio(fieldEdge, paper), greaterThanOrEqualTo(dark ? 3 : 1));
    }
    for (final ink in [navy, onCard(muted), redOnCard]) {
      expect(ratio(ink, cardBright), greaterThanOrEqualTo(4.5));
    }
  });

  /// Words in a light screen's ink would vanish on black.
  testWidgets('no screen keeps dark words in the dark', (t) async {
    final seen = <String>{};
    void look(String where) {
      for (final e in find.byType(RichText).evaluate()) {
        (e.widget as RichText).text.visitChildren((s) {
          final c = s.style?.color;
          if (s is TextSpan && (s.text?.trim().isNotEmpty ?? false) && c != null && c.a > .3) {
            seen.add(where);
            expect(c.computeLuminance(), greaterThan(.3), reason: '$where: ${s.text}');
          }
          return true;
        });
      }
      for (final e in find.byType(AppIcon).evaluate()) {
        expect(((e.widget as AppIcon).color ?? teal).computeLuminance(), greaterThan(.3), reason: '$where: ${(e.widget as AppIcon).name}');
      }
      for (final e in find.byType(TextField).evaluate()) {
        expect((e.widget as TextField).style!.color!.computeLuminance(), greaterThan(.3), reason: where);
      }
      expect(t.takeException(), isNull, reason: where);
    }

    await pumpApp(t, budget: 1000000, device: FakeDevice()..look = Appearance.dark);
    look('Home, over budget');
    await t.tapOn('Personal');
    look('Personal');
    await t.tapOn('Monthly budget');
    look('Budget');
    await t.tapOn('Save budget');
    await t.tapOn('Subscriptions');
    await t.tapOn('Add subscription');
    look('Add subscription');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tapLabel('Back');
    await t.tapLabel('Back');
    await t.tab('Activity');
    look('Activity');
    await t.tapOn('Book Nook');
    look('Transaction');
    await t.tapLabel('Back');
    await t.tab('People');
    look('People');
    await t.tapOn('Rahul');
    look('Person');
    await t.tapOn('Remind');
    look('Remind');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tapLabel('Back');
    await t.tapLabel('Add person');
    look('Add person');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tab('Wishlist');
    look('Wishlist');
    await t.tapLabel('Add transaction');
    look('+ panel');
    await t.tapOn('Expense');
    await t.tapOn('Save expense');
    look('Add expense, warned');
    await t.tapLabel('Open calculator');
    look('Calculator');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tapLabel('Back');
    await t.tab('Home');
    await t.tapLabel('Account and settings');
    look('Account');
    await t.tapOn('FAQs');
    await t.tapOn('How do I lock the app?');
    look('FAQs');
    await t.tapLabel('Back');
    await t.tapOn('Privacy policy');
    look('Privacy');
    await t.tapLabel('Back');
    await t.tapOn('Delete account');
    look('Delete account');
    expect(seen.length, 18);
  });
}
