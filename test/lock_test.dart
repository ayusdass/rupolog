import 'package:expensetracker/device.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/look.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  var clock = DateTime(2026, 12, 29, 10);
  late FakeDevice phone;
  AppLock lock(bool on, [int minutes = 0]) => AppLock(
    phone,
    LockSetting(on: on, minutes: minutes),
    now: () => clock,
  );
  setUp(() {
    phone = FakeDevice();
    clock = DateTime(2026, 12, 29, 10);
  });

  void go(WidgetTester t, List<String> states) {
    for (final s in states) {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.values.byName(s));
    }
  }

  void leave(WidgetTester t) => go(t, ['inactive', 'hidden', 'paused']);
  Future<void> comeBack(WidgetTester t) async {
    go(t, ['hidden', 'inactive', 'resumed']);
    await t.pumpAndSettle();
  }

  void expectHidden(WidgetTester t) {
    expect(find.text('Locked'), findsOneWidget);
    expect(find.textContaining('₹').hitTestable(), findsNothing);
    // What a screen reader is actually given.
    expect(find.semantics.byLabel(RegExp('₹|Rahul|Book Nook')).evaluate(), isEmpty);
    expect(find.semantics.byLabel('Unlock').evaluate(), isNotEmpty);
  }

  test('when to lock again', () {
    final left = DateTime(2026, 12, 29, 10);
    bool check(int minutes, Duration away) => shouldLock(
      LockSetting(on: true, minutes: minutes),
      left: left,
      now: left.add(away),
    );
    expect(check(0, Duration.zero), isTrue);
    expect(check(1, const Duration(seconds: 59)), isFalse);
    expect(check(1, const Duration(seconds: 60)), isTrue);
    expect(check(5, const Duration(minutes: 4)), isFalse);
    expect(check(5, const Duration(minutes: -1)), isTrue, reason: 'the clock was moved back');
    expect(shouldLock(const LockSetting(), left: left, now: left.add(const Duration(days: 1))), isFalse);
  });

  testWidgets('off by default, and turning it on needs the phone’s own check', (t) async {
    await pumpApp(t, device: phone, lock: lock(false));
    expect(find.text('Overview'), findsOneWidget);
    await t.tapLabel('Account and settings');
    phone.auth = AuthResult.cancelled;
    await t.tapOn('App Lock');
    expect(phone.saved, isNull);
    expect(find.text('Lock again'), findsNothing);
    phone.auth = AuthResult.ok;
    await t.tapOn('App Lock');
    expect((phone.saved!.on, phone.saved!.minutes, phone.previewHidden), (true, 0, true));
    expect(find.text('Lock again'), findsOneWidget);
    expect(find.text('Immediately'), findsOneWidget);
  });

  testWidgets('a locked launch shows nothing until the check passes', (t) async {
    await pumpApp(t, device: phone, lock: lock(true));
    expectHidden(t);
    for (final r in [AuthResult.cancelled, AuthResult.failed]) {
      phone.auth = r;
      await t.tapOn('Unlock');
      expectHidden(t);
    }
    phone.auth = AuthResult.ok;
    await t.tapOn('Unlock');
    expect(find.text('Locked'), findsNothing);
    expect(find.text('+₹1,500'), findsOneWidget);
  });

  testWidgets('leaving locks at once, and an open form survives', (t) async {
    await pumpApp(t, device: phone, lock: lock(true));
    await t.tapOn('Unlock');
    await t.tapLabel('Add transaction');
    await t.fill('Amount in rupees', '321');
    leave(t);
    await comeBack(t);
    expectHidden(t);
    expect(t.testTextInput.isVisible, isFalse);
    await t.tapOn('Unlock');
    expect(find.text('Add expense'), findsOneWidget);
    expect(find.text('321'), findsOneWidget);
  });

  testWidgets('panels and the back button reveal nothing while locked', (t) async {
    final pops = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'SystemNavigator.pop') pops.add(c.method);
      return null;
    });
    await pumpApp(t, device: phone, lock: lock(true));
    await t.tapOn('Unlock');
    await t.tab('People');
    await t.tapOn('Rahul');
    await t.tapOn('Remind');
    leave(t);
    await comeBack(t);
    expectHidden(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expectHidden(t);
    expect(pops, ['SystemNavigator.pop'], reason: 'back leaves the app');
    await t.tapOn('Unlock');
    expect(find.text('Remind Rahul'), findsOneWidget);
  });

  testWidgets('a delay is honoured', (t) async {
    await pumpApp(t, device: phone, lock: lock(true, 1));
    await t.tapOn('Unlock');
    leave(t);
    clock = clock.add(const Duration(seconds: 30));
    await comeBack(t);
    expect(find.text('Locked'), findsNothing);
    leave(t);
    clock = clock.add(const Duration(minutes: 2));
    await comeBack(t);
    expect(find.text('Locked'), findsOneWidget);
  });

  testWidgets('looking away without leaving does not lock', (t) async {
    await pumpApp(t, device: phone, lock: lock(true));
    await t.tapOn('Unlock');
    go(t, ['inactive', 'resumed']);
    await t.pumpAndSettle();
    expect(find.text('Locked'), findsNothing);
  });

  testWidgets('the phone’s own prompt and contact picker do not lock the app again', (t) async {
    phone.whileAway = () => go(t, ['inactive', 'hidden', 'paused', 'hidden', 'inactive', 'resumed']);
    phone.contact = (name: 'Ananya', phone: '98555 02001');
    await pumpApp(t, device: phone, lock: lock(true));
    await t.tapOn('Unlock');
    expect(find.text('Locked'), findsNothing);
    await t.tab('People');
    await t.tapLabel('Add person');
    await t.tapOn('Choose from phone contacts');
    expect(find.text('Locked'), findsNothing);
    expect(find.text('Ananya'), findsOneWidget);
  });

  testWidgets('but a picker left open for long does', (t) async {
    phone.whileAway = () {
      leave(t);
      clock = clock.add(const Duration(minutes: 10));
      go(t, ['hidden', 'inactive', 'resumed']);
    };
    await pumpApp(t, device: phone, lock: lock(true));
    phone.whileAway = null;
    await t.tapOn('Unlock');
    phone.whileAway = () {
      leave(t);
      clock = clock.add(const Duration(minutes: 10));
      go(t, ['hidden', 'inactive', 'resumed']);
    };
    await t.tab('People');
    await t.tapLabel('Add person');
    await t.tapOn('Choose from phone contacts');
    expect(find.text('Locked'), findsOneWidget);
  });

  testWidgets('weakening the lock needs the check; tightening does not', (t) async {
    await pumpApp(t, device: phone, lock: lock(true, 1));
    await t.tapOn('Unlock');
    await t.tapLabel('Account and settings');
    phone
      ..prompts = 0
      ..auth = AuthResult.cancelled;
    await t.tapOn('Lock again');
    await t.tapOn('After 5 minutes');
    expect((phone.prompts, phone.saved), (1, null));
    await t.tapOn('Lock again');
    await t.tapOn('Immediately');
    expect((phone.prompts, phone.saved!.minutes), (1, 0));
    await t.tapOn('App Lock');
    expect((phone.prompts, phone.saved!.on), (2, true));
    phone.auth = AuthResult.ok;
    await t.tapOn('App Lock');
    expect((phone.saved!.on, phone.previewHidden), (false, false));
  });

  testWidgets('a phone without a screen lock is told how to add one', (t) async {
    phone.auth = AuthResult.notSetUp;
    await pumpApp(t, device: phone, lock: lock(false));
    await t.tapLabel('Account and settings');
    await t.tapOn('App Lock');
    expect(find.text('Set a screen lock first'), findsOneWidget);
    await t.tapOn('Open phone settings');
    expect((phone.settingsOpened, phone.saved), (1, null));
  });

  testWidgets('if the screen lock was removed later, the way back is explained', (t) async {
    phone.auth = AuthResult.notSetUp;
    await pumpApp(t, device: phone, lock: lock(true));
    await t.tapOn('Unlock');
    expectHidden(t);
    expect(find.textContaining('has no screen lock now'), findsOneWidget);
    await t.tapOn('Open phone settings');
    expect(phone.settingsOpened, 1);
    phone.auth = AuthResult.ok;
    await t.tapOn('Unlock');
    expect(find.text('Overview'), findsOneWidget);
  });

  testWidgets('too many tries says to wait', (t) async {
    phone.auth = AuthResult.lockedOut;
    await pumpApp(t, device: phone, lock: lock(true));
    await t.tapOn('Unlock');
    expect(find.text('Too many tries. Wait a moment, then try again.'), findsOneWidget);
    expect(find.byType(FieldWarning), findsOneWidget);
  });
}
