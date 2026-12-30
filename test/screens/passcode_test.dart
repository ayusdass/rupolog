import 'package:expensetracker/device.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/passcode.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  late FakeDevice browser;
  var now = DateTime(2026, 12, 30, 12), steady = const Duration(hours: 1);
  setUp(() {
    browser = FakeDevice()..inBrowser = true;
    now = DateTime(2026, 12, 30, 12);
    steady = const Duration(hours: 1);
    passcodeClock = () => now;
  });
  tearDown(() => passcodeClock = DateTime.now);

  Future<void> choose(String code) => Passcode(browser).choose(code);
  AppLock lock({bool on = true, int minutes = 5}) => AppLock(
    browser,
    LockSetting(on: on, minutes: minutes),
    now: () => steady,
  );

  group('checking', () {
    test('only the right one passes, and it is not stored as typed', () async {
      await choose('246810');
      expect(browser.code, isNot(contains('246810')));
      expect((await Passcode(browser).check('246811')).ok, isFalse);
      expect((await Passcode(browser).check('246810')).ok, isTrue);
    });

    test('five wrong tries make it wait, longer each time, even after opening the page again', () async {
      await choose('246810');
      for (var i = 0; i < 4; i++) {
        expect((await Passcode(browser).check('000001')).wait, Duration.zero);
      }
      expect((await Passcode(browser).check('000001')).wait, const Duration(seconds: 30));
      expect((await Passcode(browser).check('246810')).ok, isFalse, reason: 'not even the right one yet');
      now = now.add(const Duration(seconds: 31));
      expect((await Passcode(browser).check('000001')).wait, const Duration(minutes: 1));
      now = now.add(const Duration(minutes: 2));
      expect((await Passcode(browser).check('246810')).ok, isTrue);
      expect((await Passcode(browser).check('000001')).wait, Duration.zero, reason: 'counts afresh');
    });

    test('damaged storage does not let anyone in', () async {
      browser.code = 'nonsense';
      expect((await Passcode(browser).check('246810')).ok, isFalse);
    });

    test('codes that are guessed first are refused', () {
      for (final c in ['111111', '123456', '654321', '12345', '']) {
        expect(weakPasscode(c), isNotNull, reason: c);
      }
      expect(weakPasscode('246813'), isNull);
    });
  });

  Future<void> type(WidgetTester t, String code) async {
    await t.enterText(find.byType(CodeField).last, code);
    await t.pumpAndSettle();
  }

  testWidgets('a phone has App Lock instead', (t) async {
    await pumpApp(t);
    await t.tapLabel('Account and settings');
    expect(find.text('Passcode'), findsNothing);
  });

  testWidgets('is off until chosen in Account', (t) async {
    await pumpApp(t, device: browser, lock: lock(on: false));
    await t.tapLabel('Account and settings');
    await t.tapOn('Passcode');
    await t.enterText(find.byType(CodeField).first, '246810');
    await t.enterText(find.byType(CodeField).last, '246811');
    await t.tapOn('Turn on');
    expect(find.text('The two are not the same.'), findsOneWidget);
    expect(browser.code, isNull);
    await t.enterText(find.byType(CodeField).last, '246810');
    await t.tapOn('Turn on');
    expect(find.text('Passcode is on'), findsOneWidget);
    expect((browser.saved!.on, browser.saved!.minutes), (true, 5));
    expect((await Passcode(browser).check('246810')).ok, isTrue);
    expect(find.text('After 5 minutes'), findsOneWidget);
  });

  testWidgets('opening the website asks for it, and shows nothing until then', (t) async {
    await choose('246810');
    await pumpApp(t, device: browser, lock: lock());
    expect(find.text('Enter your passcode'), findsOneWidget);
    expect(find.textContaining('₹').hitTestable(), findsNothing);
    expect(find.semantics.byLabel(RegExp('₹|Rahul|Book Nook')).evaluate(), isEmpty);
    await type(t, '135790');
    expect(find.text('That is not the passcode.'), findsOneWidget);
    await type(t, '246810');
    expect(find.text('Enter your passcode'), findsNothing);
    expect(find.text('₹12,450'), findsOneWidget);
  });

  testWidgets('it asks again after being away for long enough', (t) async {
    await choose('246810');
    await pumpApp(t, device: browser, lock: lock());
    await type(t, '246810');
    Future<void> away(Duration d) async {
      for (final s in ['inactive', 'hidden']) {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.values.byName(s));
      }
      steady += d;
      for (final s in ['inactive', 'resumed']) {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.values.byName(s));
      }
      await t.pumpAndSettle();
    }

    await away(const Duration(minutes: 1));
    expect(find.text('Enter your passcode'), findsNothing);
    await away(const Duration(minutes: 6));
    expect(find.text('Enter your passcode'), findsOneWidget);
  });

  testWidgets('turning it off, or waiting longer, needs it', (t) async {
    await choose('246810');
    await pumpApp(t, device: browser, lock: lock(minutes: 1));
    await type(t, '246810');
    await t.tapLabel('Account and settings');
    await t.tapOn('Lock again');
    await t.tapOn('After 5 minutes');
    expect(browser.saved, isNull);
    await type(t, '246810');
    expect(browser.saved!.minutes, 5);
    await t.tapOn('Passcode');
    await type(t, '000001');
    expect(find.text('That is not the passcode.'), findsOneWidget);
    expect(browser.code, isNotNull);
    await type(t, '246810');
    expect(find.text('Passcode is off'), findsOneWidget);
    expect((browser.code, browser.saved!.on), (null, false));
  });

  testWidgets('forgetting it signs out, and never just opens the records', (t) async {
    await choose('246810');
    final (accounts, _) = await startGuest(t, device: browser, lock: lock(), now: aarav);
    await t.tapOn('Forgot passcode?');
    expect(find.textContaining('come back when you sign in'), findsOneWidget);
    expect(accounts.now, aarav);
    accounts.signOutFails = true;
    await t.tapOn('Sign out');
    expect(find.text('Enter your passcode'), findsOneWidget, reason: 'still locked');
    expect(find.textContaining('₹').hitTestable(), findsNothing);
    accounts.signOutFails = false;
    await t.tapOn('Forgot passcode?');
    await t.tapOn('Sign out');
    expect(accounts.now, isNull);
    expect(find.text('Sign in to see your records'), findsOneWidget);
  });
}
