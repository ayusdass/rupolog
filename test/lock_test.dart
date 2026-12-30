import 'package:expensetracker/device.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/look.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'harness.dart';

void main() {
  var clock = const Duration(hours: 10); // since the phone was started
  late FakeDevice phone;
  AppLock lock(bool on, [int minutes = 0]) => AppLock(
    phone,
    LockSetting(on: on, minutes: minutes),
    now: () => clock,
  );
  setUp(() {
    phone = FakeDevice();
    clock = const Duration(hours: 10);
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
    const left = Duration(hours: 10);
    bool check(int minutes, Duration away) => shouldLock(
      LockSetting(on: true, minutes: minutes),
      left: left,
      now: left + away,
    );
    expect(check(0, Duration.zero), isTrue);
    expect(check(1, const Duration(seconds: 59)), isFalse);
    expect(check(1, const Duration(seconds: 60)), isTrue);
    expect(check(5, const Duration(minutes: 4)), isFalse);
    expect(check(5, const Duration(minutes: -1)), isTrue);
    expect(shouldLock(const LockSetting(), left: left, now: left + const Duration(days: 1)), isFalse);
  });

  test('time away comes from the phone’s own timer, not its clock', () {
    final a = sinceBoot(), b = sinceBoot();
    expect(a, greaterThan(Duration.zero));
    expect(b, greaterThanOrEqualTo(a));
    expect(b - a, lessThan(const Duration(seconds: 1)));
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
    phone.auth = AuthResult.cancelled;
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
    await t.unlock();
    await t.add();
    await t.fill('Amount in rupees', '321');
    phone.auth = AuthResult.cancelled;
    leave(t);
    await comeBack(t);
    expectHidden(t);
    expect(t.testTextInput.isVisible, isFalse);
    phone.auth = AuthResult.ok;
    await t.tapOn('Unlock');
    expect(find.text('Add expense'), findsOneWidget);
    expect(find.text('321'), findsOneWidget);
  });

  testWidgets('panels and the back button reveal nothing while locked', (t) async {
    await pumpApp(t, device: phone, lock: lock(true));
    await t.unlock();
    await t.tab('People');
    await t.tapOn('Rahul');
    await t.tapOn('Remind');
    phone.auth = AuthResult.cancelled;
    leave(t);
    await comeBack(t);
    expectHidden(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expectHidden(t);
    expect(phone.leftApp, 1, reason: 'back leaves the app');
    phone.auth = AuthResult.ok;
    await t.tapOn('Unlock');
    expect(find.text('Remind Rahul'), findsOneWidget);
  });

  testWidgets('a delay is honoured', (t) async {
    await pumpApp(t, device: phone, lock: lock(true, 1));
    await t.unlock();
    leave(t);
    clock += const Duration(seconds: 30);
    await comeBack(t);
    expect(find.text('Locked'), findsNothing);
    leave(t);
    phone.auth = AuthResult.cancelled;
    clock += const Duration(minutes: 2);
    await comeBack(t);
    expect(find.text('Locked'), findsOneWidget);
  });

  testWidgets('looking away without leaving does not lock', (t) async {
    await pumpApp(t, device: phone, lock: lock(true));
    await t.unlock();
    go(t, ['inactive', 'resumed']);
    await t.pumpAndSettle();
    expect(find.text('Locked'), findsNothing);
  });

  testWidgets('the phone’s own prompt and contact picker do not lock the app again', (t) async {
    phone.whileAway = () => go(t, ['inactive', 'hidden', 'paused', 'hidden', 'inactive', 'resumed']);
    phone.contact = (name: 'Ananya', phone: '98555 02001');
    await pumpApp(t, device: phone, lock: lock(true));
    await t.unlock();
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
      clock += const Duration(minutes: 10);
      go(t, ['hidden', 'inactive', 'resumed']);
    };
    await pumpApp(t, device: phone, lock: lock(true));
    phone.whileAway = null;
    await t.unlock();
    phone.whileAway = () {
      leave(t);
      clock += const Duration(minutes: 10);
      go(t, ['hidden', 'inactive', 'resumed']);
    };
    phone.auth = AuthResult.cancelled;
    await t.tab('People');
    await t.tapLabel('Add person');
    await t.tapOn('Choose from phone contacts');
    expect(find.text('Locked'), findsOneWidget);
  });

  testWidgets('weakening the lock needs the check; tightening does not', (t) async {
    await pumpApp(t, device: phone, lock: lock(true, 1));
    await t.unlock();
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
    await t.unlock();
    expect(find.text('Too many tries. Wait a moment, then try again.'), findsOneWidget);
    expect(find.byType(FieldWarning), findsOneWidget);
  });

  group('a correct check opens the app whatever order the phone reports things in', () {
    const away = ['inactive', 'hidden', 'paused'], back = ['hidden', 'inactive', 'resumed'];
    for (final (name, before, after) in [
      ('answer first, return after', away, back),
      ('return first, answer after', [...away, ...back], <String>[]),
      ('answer while still coming back', [...away, 'hidden'], ['inactive', 'resumed']),
    ]) {
      testWidgets(name, (t) async {
        phone.whileAway = () => go(t, before);
        await pumpApp(t, device: phone, lock: lock(true));
        await t.unlock();
        go(t, after);
        await t.pumpAndSettle();
        expect(find.text('Locked'), findsNothing);
        expect(find.text('Overview'), findsOneWidget);
      });
    }
  });

  testWidgets('records are covered before the app is drawn again', (t) async {
    await pumpApp(t, device: phone, lock: lock(true));
    await t.unlock();
    leave(t);
    go(t, ['hidden', 'inactive']);
    await t.pump();
    expectHidden(t);
  });

  testWidgets('walking away from an open prompt still locks', (t) async {
    await pumpApp(t, device: phone, lock: lock(true));
    await t.unlock();
    await t.tapLabel('Account and settings');
    phone
      ..auth = AuthResult.cancelled
      ..whileAway = () {
        leave(t);
        clock += const Duration(hours: 1);
        go(t, ['hidden', 'inactive', 'resumed']);
      };
    await t.tapOn('App Lock');
    expect(find.text('Locked'), findsOneWidget);
  });

  testWidgets('pages do not follow a back swipe under the lock', (t) async {
    await pumpApp(t, device: phone, lock: lock(false));
    final builder = appTheme().pageTransitionsTheme.builders[TargetPlatform.android];
    expect(builder, isNot(isA<PredictiveBackPageTransitionsBuilder>()));
    expect(builder, isNotNull);
  });

  testWidgets('a screenshot or the notification panel covers nothing', (t) async {
    await pumpApp(t, device: phone, lock: lock(true));
    await t.unlock();
    // The screen loses focus for a moment, but the app is still the one in front.
    go(t, ['inactive']);
    await t.pump();
    expect(find.text('Overview').hitTestable(), findsOneWidget);
    go(t, ['resumed']);
    await t.pumpAndSettle();
    expect(find.text('Overview').hitTestable(), findsOneWidget);
    expect(phone.prompts, 1);
  });

  testWidgets('recent apps shows no records, but the phone’s own prompt covers nothing', (t) async {
    await pumpApp(t, device: phone, lock: lock(true, 5));
    await t.unlock();
    go(t, ['inactive']);
    phone.front(false);
    await t.pump();
    expect(find.semantics.byLabel(RegExp('₹')).evaluate(), isEmpty);
    expect(find.text('Overview').hitTestable(), findsNothing);
    expect(find.text('Locked'), findsNothing, reason: 'it is only covered');
    phone.front(true);
    go(t, ['resumed']);
    await t.pump();
    expect(find.text('Overview').hitTestable(), findsOneWidget);
    await t.tapLabel('Account and settings');
    phone.whileAway = () {
      go(t, ['inactive']);
      phone.front(false);
    };
    await t.tapOn('App Lock');
    phone.front(true);
    go(t, ['resumed']);
    await t.pump();
    expect(find.text('App Lock').hitTestable(), findsOneWidget);
    go(t, ['inactive']);
    phone.front(false);
    await t.pump();
    expect(find.text('App Lock').hitTestable(), findsOneWidget, reason: 'with the lock off nothing is covered');
  });

  group('asks by itself, like a banking app', () {
    testWidgets('when opened', (t) async {
      await pumpApp(t, device: phone, lock: lock(true));
      expect(phone.prompts, 1);
      expect(find.text('Overview').hitTestable(), findsOneWidget);
    });

    testWidgets('and when returned to', (t) async {
      await pumpApp(t, device: phone, lock: lock(true));
      leave(t);
      clock += const Duration(minutes: 1);
      await comeBack(t);
      expect(phone.prompts, 2);
      expect(find.text('Overview').hitTestable(), findsOneWidget);
    });

    testWidgets('not while the app is still behind something', (t) async {
      await pumpApp(t, device: phone, lock: lock(true));
      leave(t);
      go(t, ['hidden', 'inactive']);
      await t.pump();
      expect(phone.prompts, 1);
      go(t, ['resumed']);
      await t.pumpAndSettle();
      expect(phone.prompts, 2);
    });

    testWidgets('once: after cancelling it waits for Unlock', (t) async {
      phone
        ..auth = AuthResult.cancelled
        ..whileAway = () => go(t, ['inactive', 'hidden', 'paused', 'hidden', 'inactive', 'resumed']);
      await pumpApp(t, device: phone, lock: lock(true));
      await t.pump(const Duration(seconds: 3));
      expect(phone.prompts, 1);
      expectHidden(t);
      // The answer can also come just before the return.
      phone.whileAway = () => leave(t);
      await t.tapOn('Unlock');
      await comeBack(t);
      expect(phone.prompts, 2);
      expectHidden(t);
    });

    testWidgets('but again after leaving and coming back', (t) async {
      phone.auth = AuthResult.cancelled;
      await pumpApp(t, device: phone, lock: lock(true));
      expect(phone.prompts, 1);
      leave(t);
      clock += const Duration(minutes: 1);
      phone.auth = AuthResult.ok;
      await comeBack(t);
      expect(phone.prompts, 2);
      expect(find.text('Overview').hitTestable(), findsOneWidget);
    });

    testWidgets('never when App Lock is off', (t) async {
      await pumpApp(t, device: phone, lock: lock(false));
      leave(t);
      clock += const Duration(hours: 1);
      await comeBack(t);
      expect(phone.prompts, 0);
    });
  });
}
