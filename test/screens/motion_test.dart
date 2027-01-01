import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/screens/common.dart';
import 'package:expensetracker/screens/entry_form.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show PageView;
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  List<String> buzzes(WidgetTester t) {
    final all = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'HapticFeedback.vibrate') all.add('${c.arguments}');
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    return all;
  }

  testWidgets('holding a row and then swiping it to the right edits it', (t) async {
    final buzz = buzzes(t);
    await pumpApp(t);
    await t.tab('Activity');
    Future<void> holdAndMove(double dx) async {
      final finger = await t.startGesture(t.getCenter(find.text('Book Nook')));
      await t.pump(const Duration(milliseconds: 300));
      for (var i = 0; i < 6; i++) {
        await finger.moveBy(Offset(dx / 6, 0));
        await t.pump();
      }
      await finger.up();
      await t.pumpAndSettle();
    }

    await holdAndMove(0);
    expect(find.text('Hold it and swipe right to edit'), findsOneWidget, reason: 'held, but not swiped');
    expect(find.text('Payment type'), findsNothing, reason: 'nor opened');
    await holdAndMove(50);
    expect(find.byType(EntryForm), findsNothing, reason: 'not far enough');
    await holdAndMove(-180);
    expect(find.byType(EntryForm), findsNothing, reason: 'the other way');
    buzz.clear();
    await holdAndMove(180);
    expect(t.widget<EntryForm>(find.byType(EntryForm)).existing!.merchant, 'Book Nook');
    expect(buzz, ['HapticFeedbackType.selectionClick', 'HapticFeedbackType.lightImpact'], reason: 'held, then far enough');
  });

  testWidgets('wishes and subscriptions are edited the same way, unless turned off', (t) async {
    const rent = Subscription(id: 's', name: 'Rent', paise: 500000, next: '2027-01-05', day: 5, category: 'Bills');
    for (final on in [true, false]) {
      await t.pumpWidget(const SizedBox()); // closes what the last round left open
      await pumpApp(t, device: FakeDevice()..swipe = on, subscriptions: [rent]);
      Future<void> holdAndSwipe(String row) async {
        final finger = await t.startGesture(t.getCenter(find.text(row)));
        await t.pump(const Duration(milliseconds: 300));
        for (var i = 0; i < 6; i++) {
          await finger.moveBy(const Offset(30, 0));
          await t.pump();
        }
        await finger.up();
        await t.pumpAndSettle();
      }

      final sheet = on ? findsOneWidget : findsNothing;
      await t.tab('Wishlist');
      await holdAndSwipe('Backpack');
      expect(find.text('Save changes'), sheet);
      if (on) await t.tapOn('Cancel');
      await t.tab('Home');
      await t.tapOn('Personal');
      await t.tapOn('Subscriptions');
      await holdAndSwipe('Rent');
      expect(find.text('Save changes'), sheet);
    }
  });

  testWidgets('swiping to edit can be turned off in Account, and stays off', (t) async {
    final phone = FakeDevice();
    await pumpApp(t, device: phone);
    await t.tapLabel('Account and settings');
    await t.tapOn('Hold and swipe to edit');
    expect(phone.swipe, isFalse);
    await t.tapLabel('Back');
    for (final again in [false, true]) {
      if (again) await pumpApp(t, device: phone); // the app opened anew
      final finger = await t.startGesture(t.getCenter(find.text('Book Nook')));
      await t.pump(const Duration(milliseconds: 300));
      for (var i = 0; i < 6; i++) {
        await finger.moveBy(const Offset(30, 0));
        await t.pump();
      }
      await finger.up();
      await t.pumpAndSettle();
      expect(find.byType(EntryForm), findsNothing);
      expect(find.byType(TxRow), findsWidgets);
    }
    await t.tapOn(find.text('Book Nook'));
    expect(find.text('Payment type'), findsOneWidget, reason: 'a tap still opens it');
  });

  testWidgets('swiping a row without holding it turns the page, either way', (t) async {
    await pumpApp(t);
    double page() => t.widget<PageView>(find.byType(PageView)).controller!.page!;
    for (final (dx, to) in [(300.0, 0.0), (-300.0, 2.0)]) {
      await t.tab('Activity');
      await t.fling(find.text('Book Nook').last, Offset(dx, 0), 1200);
      await t.pumpAndSettle();
      expect(page(), to);
      expect(find.byType(EntryForm), findsNothing);
    }
  });

  testWidgets('a screen reader can edit a row without swiping', (t) async {
    final handle = t.ensureSemantics();
    await pumpApp(t);
    final row = t.getSemantics(find.descendant(of: find.byType(TxRow).first, matching: find.byType(Pressable)));
    final id = row.getSemanticsData().customSemanticsActionIds!.single;
    expect(CustomSemanticsAction.getAction(id)!.label, 'Edit');
    handle.dispose();
  });

  testWidgets('saving gives a light tap, and the total counts up to the new amount', (t) async {
    final buzz = buzzes(t);
    await pumpApp(t);
    await t.add();
    await t.fill('Amount in rupees', '1000');
    await t.tap(find.text('Save expense'));
    await t.pump();
    expect(buzz, ['HapticFeedbackType.lightImpact']);
    final seen = <String>{};
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 25));
      for (final w in t.widgetList<BigAmount>(find.byType(BigAmount, skipOffstage: false))) {
        if (w.text.startsWith('₹1')) seen.add(w.text);
      }
    }
    expect(seen.length, greaterThan(4));
    await t.pumpAndSettle();
    expect(find.text('₹13,450'), findsOneWidget);
  });

  testWidgets('with animations turned off everything changes at once', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    await pumpApp(t);
    await t.tapOn('Dec');
    await t.tap(find.text('Nov').last);
    await t.pump();
    await t.pump();
    expect(find.text('₹7,920'), findsWidgets);
    expect(t.takeException(), isNull);
    await t.tapLabel('Account and settings');
    await t.tapOn('FAQs');
    await t.tap(find.byType(Pressable).at(1));
    await t.pump();
    await t.pump(const Duration(milliseconds: 20));
    expect(t.takeException(), isNull, reason: 'an answer opens');
  });
}
