import 'package:expensetracker/look.dart';
import 'package:expensetracker/screens/common.dart';
import 'package:expensetracker/screens/entry_form.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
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

  testWidgets('swiping a row to the right edits it', (t) async {
    final buzz = buzzes(t);
    await pumpApp(t);
    await t.drag(find.text('Book Nook'), const Offset(60, 0));
    await t.pumpAndSettle();
    expect(find.byType(EntryForm), findsNothing, reason: 'too short to mean it');
    await t.drag(find.text('Book Nook'), const Offset(180, 0));
    await t.pumpAndSettle();
    expect(t.widget<EntryForm>(find.byType(EntryForm)).existing!.merchant, 'Book Nook');
    expect(buzz, ['HapticFeedbackType.lightImpact']);
  });

  testWidgets('swiping a row to the left still turns the page', (t) async {
    await pumpApp(t);
    await t.fling(find.text('Book Nook'), const Offset(-300, 0), 1200);
    await t.pumpAndSettle();
    expect(find.text('Activity').hitTestable(), findsNWidgets(2), reason: 'its title and its tab');
    expect(find.byType(EntryForm), findsNothing);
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
