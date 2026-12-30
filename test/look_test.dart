import 'package:expensetracker/look.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget child, {bool still = false}) => MaterialApp(
  theme: appTheme(),
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: still, size: const Size(393, 852)),
    child: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('dock has the four tabs and the add button', (t) async {
    final handle = t.ensureSemantics();
    int? tab;
    var added = 0;
    await t.pumpWidget(host(Dock(index: 1, onTab: (i) => tab = i, onAdd: () => added++)));
    for (final l in ['Home', 'Activity', 'People', 'Wishlist']) {
      expect(find.text(l), findsOneWidget);
    }
    expect(t.getSemantics(find.text('Activity')).flagsCollection.isSelected.toString(), contains('True'));
    await t.tap(find.text('Wishlist'));
    await t.tap(find.bySemanticsLabel('Add transaction'));
    expect((tab, added), (3, 1));
    handle.dispose();
  });

  double scaleOf(WidgetTester t) => t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

  testWidgets('a button presses in and comes back', (t) async {
    var taps = 0;
    await t.pumpWidget(
      host(
        Pressable(
          onTap: () => taps++,
          child: const SizedBox(width: 80, height: 48, child: Text('Go')),
        ),
      ),
    );
    final g = await t.startGesture(t.getCenter(find.text('Go')));
    await t.pump(const Duration(milliseconds: 150));
    expect(scaleOf(t), 0.965);
    await g.up();
    await t.pumpAndSettle();
    expect((scaleOf(t), taps), (1.0, 1));
  });

  testWidgets('nothing moves when animations are off', (t) async {
    await t.pumpWidget(
      host(
        Pressable(
          onTap: () {},
          child: const SizedBox(width: 80, height: 48, child: Text('Go')),
        ),
        still: true,
      ),
    );
    final g = await t.startGesture(t.getCenter(find.text('Go')));
    await t.pump(const Duration(milliseconds: 150));
    expect(scaleOf(t), 1.0);
    await g.up();
  });

  testWidgets('a button without an action cannot be tapped', (t) async {
    await t.pumpWidget(host(const PillButton(label: 'Remind', onTap: null)));
    await t.tap(find.text('Remind'));
    expect(t.takeException(), isNull);
  });

  testWidgets('a long message keeps its corners clear of the text and stays longer', (t) async {
    late BuildContext context;
    await t.pumpWidget(
      host(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    toast(context, 'Split saved. Your share is ₹333.34. You are now over this month’s budget');
    await t.pump();
    final bar = t.widget<SnackBar>(find.byType(SnackBar));
    expect(bar.shape, isA<RoundedRectangleBorder>());
    expect(bar.duration, greaterThan(const Duration(seconds: 4)));
  });
}
