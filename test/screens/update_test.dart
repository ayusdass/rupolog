import 'package:expensetracker/about.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  test('versions are compared as numbers', () {
    for (final (a, b, newer) in [
      ('1.10.0', '1.9.9', true),
      ('2.0.0', '1.9.9', true),
      ('1.5.1', '1.5.0', true),
      ('1.5.0', '1.5.0', false),
      ('1.4.9', '1.5.0', false),
    ]) {
      expect(isNewer(a, than: b), newer, reason: '$a over $b');
    }
  });

  test('only a release of this app is believed', () {
    expect(releaseVersion({'tag_name': 'v1.6.0'}), '1.6.0');
    for (final odd in [
      null,
      'v1.6.0',
      <String, Object>{},
      {'tag_name': 'v1.6'},
      {'tag_name': 'v1.6.0/../../evil'},
      {'message': 'rate limit'},
    ]) {
      expect(releaseVersion(odd), isNull, reason: '$odd');
    }
  });

  testWidgets('Update the app says so when there is nothing newer, or no internet', (t) async {
    final phone = FakeDevice();
    await pumpApp(t, device: phone);
    await t.tapLabel('Account and settings');
    await t.tapOn('Update the app');
    expect(find.text('You have the newest version.'), findsOneWidget);
    phone.newest = null;
    await t.tapOn('Update the app');
    expect(find.text('Could not check. Look at your internet and try again.'), findsOneWidget);
    expect(phone.links, isEmpty);
  });

  testWidgets('a newer version is downloaded only after asking', (t) async {
    final phone = FakeDevice()..newest = '99.0.1';
    await pumpApp(t, device: phone);
    await t.tapLabel('Account and settings');
    await t.tapOn('Update the app');
    expect(find.text('Version 99.0.1 is ready'), findsOneWidget);
    await t.tapOn('Not now');
    expect(phone.links, isEmpty);
    await t.tapOn('Update the app');
    await t.tapOn('Download');
    expect(phone.links, ['https://github.com/ayusdass/rupolog/releases/download/v99.0.1/Rupolog-99.0.1.apk']);
  });

  testWidgets('Home says that a newer version is out, and Later waits for another day', (t) async {
    final phone = FakeDevice();
    await pumpApp(t, device: phone);
    expect(find.text('A new version is ready'), findsNothing);
    phone.newest = '99.0.1';
    await pumpApp(t, device: phone, today: () => '2026-12-30');
    expect(find.text('A new version is ready'), findsOneWidget);
    await t.tapOn('Update');
    await t.tapOn('Download');
    expect(phone.links, hasLength(1));
    await t.tapOn('Later');
    expect(find.text('A new version is ready'), findsNothing);
    await pumpApp(t, device: phone, today: () => '2026-12-30');
    expect(find.text('A new version is ready'), findsNothing, reason: 'the same day');
    await pumpApp(t, device: phone, today: () => '2026-12-31');
    expect(find.text('A new version is ready'), findsOneWidget);
  });

  testWidgets('the website does not offer it', (t) async {
    await pumpApp(
      t,
      device: FakeDevice()
        ..inBrowser = true
        ..newest = '99.0.1',
    );
    expect(find.text('A new version is ready'), findsNothing);
    await t.tapLabel('Account and settings');
    expect(find.text('Update the app'), findsNothing);
  });
}
