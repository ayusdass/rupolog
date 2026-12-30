import 'dart:io';

import 'package:expensetracker/about.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../harness.dart';

void main() {
  late FakeDevice phone;
  setUp(() => phone = FakeDevice());

  Future<void> open(WidgetTester t, String page, {Size size = const Size(393, 852), double textScale = 1}) async {
    await pumpApp(t, device: phone, size: size, textScale: textScale);
    await t.tapLabel('Account and settings');
    await t.tapOn(page);
  }

  testWidgets('a question opens to its answer and closes again', (t) async {
    await open(t, 'FAQs');
    for (final q in faqs) {
      expect(find.text(q.title), findsOneWidget);
      expect(find.text(q.text), findsNothing);
    }
    await t.tapOn(faqs.first.title);
    expect(find.text(faqs.first.text), findsOneWidget);
    await t.tapOn(faqs.first.title);
    expect(find.text(faqs.first.text), findsNothing);
  });

  testWidgets('contact us opens an email, and copies the address if none opens', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    await open(t, 'Contact us');
    await t.tapOn('Write an email');
    expect(phone.links.single, startsWith('mailto:$contactEmail?'));
    expect(copied, isNull);
    phone.linkFails = true;
    await t.tapOn('Contact us');
    await t.tapOn('Write an email');
    expect(copied, contactEmail);
    expect(find.text('No email app opened. The address is copied.'), findsOneWidget);
  });

  testWidgets('the app can be shared, and trouble is explained', (t) async {
    await open(t, 'Share with friends');
    expect(phone.shares, 1);
    phone.shareFails = true;
    await t.tapOn('Share with friends');
    expect(find.text('The app file could not be shared. Please try again.'), findsOneWidget);
  });

  testWidgets('the phone app says that there is a website too, and the website does not', (t) async {
    await pumpApp(t, device: phone);
    await t.tapLabel('Account and settings');
    expect(find.text('Rupolog is on the web too'), findsOneWidget);
    await t.tapOn('Open rupolog.web.app');
    expect(phone.links.single, 'https://rupolog.web.app');
    phone.linkFails = true;
    await t.tapOn('Open rupolog.web.app');
    expect(find.text('No browser opened. The address is rupolog.web.app.'), findsOneWidget);
  });

  testWidgets('the website does not advertise itself', (t) async {
    await pumpApp(t, device: phone..inBrowser = true);
    await t.tapLabel('Account and settings');
    expect(find.text('Rupolog is on the web too'), findsNothing);
  });

  testWidgets('about, privacy and terms can be read', (t) async {
    await open(t, 'About Rupolog');
    expect(find.text('Version $appVersion'), findsOneWidget);
    await t.tapOn('Open source licences');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tapLabel('Back');
    await t.tapOn('Privacy policy');
    expect(find.text(privacyIntro), findsOneWidget);
    await t.tapOn('Deleting your data');
    await t.tapLabel('Back');
    await t.tapOn('Terms and conditions');
    await t.tapOn('No guarantee');
  });

  testWidgets('they fit a small screen with very large text', (t) async {
    await open(t, 'FAQs', size: const Size(320, 640), textScale: 2);
    await t.tapOn(faqs[1].title);
    expect(t.takeException(), isNull);
    await t.tapLabel('Back');
    for (final page in ['About Rupolog', 'Privacy policy', 'Terms and conditions']) {
      await t.tapOn(page);
      expect(t.takeException(), isNull, reason: page);
      await t.tapLabel('Back');
    }
  });

  test('the version shown is the one being built', () {
    final built = RegExp(r'^version: ([\d.]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())![1];
    expect(appVersion, built);
  });
}
