import 'package:expensetracker/about.dart';
import 'package:expensetracker/device.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/screens/common.dart';
import 'package:expensetracker/screens/footer.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  late FakeDevice browser;
  setUp(() => browser = FakeDevice()..inBrowser = true);
  const desktop = Size(1440, 900);

  testWidgets('a browser is not offered what only a phone can do', (t) async {
    await pumpApp(t, device: browser);
    await t.tapLabel('Account and settings');
    for (final s in ['App Lock', 'Share with friends']) {
      expect(find.text(s), findsNothing, reason: s);
    }
    expect(find.text('My UPI ID'), findsOneWidget);
    await t.tapOn('FAQs');
    for (final q in faqs.where((q) => phoneOnly.contains(q.title))) {
      expect(find.text(q.title), findsNothing, reason: q.title);
    }
    expect(find.text(faqs.first.title), findsOneWidget);
    await t.tapLabel('Back');
    await t.tapOn('Sign out');
    expect(find.textContaining('in this browser is removed'), findsOneWidget);
    await t.tapOn('Cancel');
    await t.tapLabel('Back');
    await t.tab('People');
    await t.tapLabel('Add person');
    expect(find.text('Choose from phone contacts'), findsNothing);
    expect(find.text('Name'), findsOneWidget);
  });

  testWidgets('the phone app mentions the website below Privacy, above Help', (t) async {
    await pumpApp(t);
    await t.tapLabel('Account and settings');
    final at = [
      for (final s in ['Privacy', 'Rupolog is on the web too', 'Help and support']) t.getTopLeft(find.text(s)).dy,
    ];
    expect(at, [...at]..sort());
  });

  test('every phone-only question exists', () {
    expect(phoneOnly.difference({for (final q in faqs) q.title}), isEmpty);
  });

  testWidgets('the website has a footer on every tab, and the phone app has none', (t) async {
    for (final size in [desktop, const Size(393, 852)]) {
      await pumpApp(t, device: browser, size: size);
      for (final tab in ['Home', 'Activity', 'People', 'Wishlist']) {
        await t.tapOn(find.text(tab).last);
        await t.scrollUntilVisible(find.byType(SiteFooter), 400, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).last);
        await t.pumpAndSettle();
        expect(find.byType(SiteFooter), findsOneWidget, reason: tab);
      }
      expect(t.takeException(), isNull);
    }
    await pumpApp(t);
    expect(find.byType(SiteFooter), findsNothing);
  });

  testWidgets('the Android app is offered in the side bar, and in the footer only where there is none', (t) async {
    await pumpApp(t, device: browser, size: desktop);
    final offer = find.descendant(of: find.byType(SideBar), matching: find.text('Get the Android app'));
    expect(t.getTopLeft(offer).dy, greaterThan(t.getBottomLeft(find.descendant(of: find.byType(SideBar), matching: find.text('Wishlist'))).dy));
    expect(find.text('Android app'), findsNothing);
    await t.tapOn(offer);
    expect(browser.links.single, 'https://github.com/ayusdass/rupolog/releases/latest');
    t.view.physicalSize = const Size(393, 852);
    await t.pumpAndSettle();
    expect(find.text('Android app'), findsOneWidget);
  });

  testWidgets('the phone app does not offer itself on a wide screen', (t) async {
    await pumpApp(t, size: desktop);
    expect(find.byType(SideBar), findsOneWidget);
    expect(find.text('Get the Android app'), findsNothing);
  });

  group('Add to Home Screen', () {
    const title = 'Keep Rupolog on your Home Screen';

    testWidgets('is suggested on an iPhone, with the steps, until it is closed', (t) async {
      browser.homeScreen = AddHome.iPhone;
      await pumpApp(t, device: browser);
      expect(find.text(title), findsOneWidget);
      expect(find.textContaining('tap Share, then Add to Home Screen'), findsOneWidget);
      await t.tapLabel('Close this suggestion');
      expect(find.text(title), findsNothing);
      expect(browser.homeTipClosed, isTrue);
    });

    testWidgets('is one tap where the browser can do it', (t) async {
      browser.homeScreen = AddHome.button;
      await pumpApp(t, device: browser);
      await t.tapOn('Add');
      expect(browser.addedToHome, 1);
      expect(find.text(title), findsNothing);
    });

    testWidgets('speaks of the computer on a computer', (t) async {
      browser.homeScreen = AddHome.button;
      await pumpApp(t, device: browser, size: desktop);
      expect(find.text('Keep Rupolog on this computer'), findsOneWidget);
    });

    testWidgets('waits for a browser that says so a little later', (t) async {
      await pumpApp(t, device: browser);
      expect(find.text(title), findsNothing);
      browser.homeScreen = AddHome.button;
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('does not come back once closed, nor when already added, nor in the phone app', (t) async {
      browser
        ..homeScreen = AddHome.menu
        ..homeTipClosed = true;
      await pumpApp(t, device: browser);
      await t.pump(const Duration(seconds: 3));
      expect(find.text(title), findsNothing);
    });

    testWidgets('leaves the phone app alone', (t) async {
      await pumpApp(t);
      await t.pump(const Duration(seconds: 3));
      expect(find.text(title), findsNothing);
    });
  });

  testWidgets('the footer leads to the owner, the code, the policy and the terms', (t) async {
    await pumpApp(t, device: browser, size: desktop);
    await t.tapLabel('Ayus’s GitHub profile');
    await t.tapLabel('Ayus’s Instagram profile');
    await t.tapOn('View source on GitHub');
    expect(browser.links, ['https://github.com/ayusdass', 'https://www.instagram.com/ayusdass', 'https://github.com/ayusdass/rupolog']);
    for (final page in ['Privacy', 'Terms']) {
      await t.tapOn(page);
      expect(find.textContaining('Last changed on'), findsOneWidget, reason: page);
      await t.tapLabel('Back');
    }
    await t.tapOn('Contact');
    expect(find.text('Write an email'), findsOneWidget);
  });

  testWidgets('a desktop has a side bar instead of the dock, and two columns', (t) async {
    await pumpApp(t, device: browser, size: desktop);
    expect(find.byType(Dock), findsNothing);
    final bar = t.getRect(find.byType(SideBar)), amount = t.getRect(find.text('₹12,450')), rows = t.getRect(find.byType(TxRow).first);
    expect(bar.right, lessThan(amount.left));
    expect(rows.left, greaterThan(amount.right));
    expect(rows.width, lessThan(700));
    for (final (tab, title) in [('Activity', 'Activity'), ('People', 'People'), ('Wishlist', 'Wishlist'), ('Home', 'Overview')]) {
      await t.tapOn(find.descendant(of: find.byType(SideBar), matching: find.text(tab)));
      expect(
        find.descendant(of: find.byType(PageHeader), matching: find.text(title)).hitTestable(),
        findsOneWidget,
        reason: tab,
      );
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('forms and panels keep a readable width on a desktop', (t) async {
    await pumpApp(t, device: browser, size: desktop);
    await t.tapOn('Add');
    expect(t.getSize(find.byType(GlassTile).first).width, lessThan(300));
    await t.tapOn('Expense');
    expect(t.getSize(find.byType(GlassCard).first).width, lessThan(720));
    await t.fill('Amount in rupees', '100');
    await t.tapOn('Save expense');
    expect(find.text('₹12,550'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a window can be made narrow and wide again without losing the page', (t) async {
    await pumpApp(t, device: browser, size: desktop);
    await t.tapOn(find.descendant(of: find.byType(SideBar), matching: find.text('People')));
    for (final (size, dock) in [
      (const Size(393, 852), findsOneWidget),
      (const Size(791, 805), findsNothing),
      (const Size(844, 390), findsNothing),
      (desktop, findsNothing),
    ]) {
      t.view.physicalSize = size;
      await t.pumpAndSettle();
      expect(find.byType(Dock), dock, reason: '$size');
      expect(find.text('Rahul').hitTestable(), findsOneWidget, reason: '$size');
      expect(t.takeException(), isNull);
    }
  });
}
