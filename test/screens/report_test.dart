import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  testWidgets('a month as a spreadsheet, with real amounts also when they are hidden', (t) async {
    final phone = FakeDevice();
    await pumpApp(t, device: phone, budget: 1500000);
    await t.tapLabel('Hide amounts');
    await t.tapOn('Personal');
    await t.tapOn('Monthly report');
    expect(find.text('Report for December 2026'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    await t.tapOn('Spreadsheet');
    final (name, text) = phone.copies.single;
    expect(name, 'Rupolog-December-2026.csv');
    expect(text, contains('Total spent,12450'));
  });

  testWidgets('a failed save is said, and an empty month has no report', (t) async {
    await pumpApp(t, device: FakeDevice()..copyFails = true);
    await t.tapOn('Personal');
    await t.tapOn('Monthly report');
    await t.tapOn('Spreadsheet');
    expect(find.text('The file could not be saved. Please try again.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await pumpApp(t, txs: const []);
    await t.tapOn('Personal');
    await t.tapOn('Monthly report');
    expect(find.text('Nothing was added in December 2026'), findsOneWidget);
    expect(find.text('PDF'), findsNothing);
  });
}
