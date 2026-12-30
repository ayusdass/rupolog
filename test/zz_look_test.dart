// Draws the pictures for the README. Run by hand:
// flutter test --update-goldens test/zz_look_test.dart
import 'package:expensetracker/look.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('pictures for the README', (t) async {
    debugDisableShadows = false;
    await pumpApp(t, budget: 1500000);
    await t.runAsync(() => precacheImage(const AssetImage('assets/logo.png'), t.element(find.byType(AppPage).first)));
    void size(double w, double h) => t.view
      ..physicalSize = Size(w * 2, h * 2)
      ..devicePixelRatio = 2;
    Future<void> picture(String name) async {
      await t.pumpAndSettle();
      await expectLater(find.byWidgetPredicate((w) => w.runtimeType.toString() == 'MaterialApp'), matchesGoldenFile('../docs/pictures/$name.png'));
    }

    size(393, 852);
    await picture('home');
    await t.tab('Activity');
    await picture('activity');
    await t.tab('People');
    await picture('people');
    await t.tab('Home');
    await t.tapLabel('Account and settings');
    await picture('account');
    await t.tapLabel('Back');
    size(1280, 800);
    await picture('desktop');
    debugDisableShadows = true;
  }, skip: !autoUpdateGoldenFiles);
}
