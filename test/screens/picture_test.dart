import 'dart:typed_data';

import 'package:expensetracker/app.dart';
import 'package:expensetracker/device.dart';
import 'package:expensetracker/lock.dart';
import 'package:expensetracker/look.dart';
import 'package:expensetracker/session.dart';
import 'package:expensetracker/store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  const url = 'https://example.com/me.png';

  /// The pictures now shown in circles, as addresses or bytes.
  List<Object> shown(WidgetTester t) => [
    for (final i in t.widgetList<Image>(find.descendant(of: find.byType(Avatar), matching: find.byType(Image))))
      switch (i.image) {
        NetworkImage(:final url) => url,
        MemoryImage(:final bytes) => bytes,
        _ => i.image,
      },
  ];

  Future<AppData> start(WidgetTester t, FakeDevice phone, {String picture = url}) async {
    t.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final data = AppData(FakeFirebaseFirestore(), 'A');
    addTearDown(data.dispose);
    final account = Account(uid: 'A', name: 'Aarav', email: 'aarav@example.com', picture: picture);
    await t.pumpWidget(
      ExpenseApp(
        session: Session(account: account, accounts: FakeAccounts(), signOut: () async {}, delete: () async {}),
        data: data,
        today: () => '2026-12-29',
        device: phone,
        lock: AppLock(phone, const LockSetting()),
      ),
    );
    await t.pumpAndSettle();
    return data;
  }

  testWidgets('shows the Google picture on Home and in Account, or the letter if it does not load', (t) async {
    await start(t, FakeDevice());
    expect(shown(t), [url]);
    expect(
      find.descendant(of: find.byType(Avatar), matching: find.text('A')),
      findsOneWidget,
      reason: 'nothing loads in a test',
    );
    await t.tapLabel('Account and settings');
    expect(shown(t), contains(url));
  });

  testWidgets('an account without a picture keeps its letter', (t) async {
    await start(t, FakeDevice(), picture: '');
    expect(shown(t), isEmpty);
    expect(find.descendant(of: find.byType(Avatar), matching: find.text('A')), findsOneWidget);
  });

  testWidgets('an own picture replaces it, and can be taken away again', (t) async {
    final phone = FakeDevice()..picked = dot, d = await start(t, phone);
    await t.tapLabel('Account and settings');
    await t.tapLabel('Change profile picture');
    expect(find.text('Use my Google picture'), findsNothing);
    await t.tapOn('Choose a picture');
    expect(d.picture, dot);
    expect(shown(t), everyElement(dot));
    await t.tapLabel('Change profile picture');
    await t.tapOn('Use my Google picture');
    expect(d.picture, isNull);
    expect(shown(t), everyElement(url));
  });

  testWidgets('backing out changes nothing, and trouble is explained', (t) async {
    final phone = FakeDevice(), d = await start(t, phone);
    await t.tapLabel('Account and settings');
    Future<void> choose() async {
      await t.tapLabel('Change profile picture');
      await t.tapOn('Choose a picture');
    }

    await choose();
    expect(d.picture, isNull);
    expect(find.text('That picture could not be used. Please try another.'), findsNothing);
    for (final trouble in [
      () => phone.pickFails = true,
      () => phone
        ..pickFails = false
        ..picked = Uint8List(400000),
    ]) {
      trouble();
      await choose();
      expect(find.text('That picture could not be used. Please try another.'), findsOneWidget);
      await t.pump(const Duration(seconds: 8));
      await t.pumpAndSettle();
    }
    expect(d.picture, isNull);
  });
}
