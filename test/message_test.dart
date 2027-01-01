import 'package:expensetracker/device.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a text message opens filled in on every kind of device', () {
    String on(TargetPlatform p) {
      debugDefaultTargetPlatformOverride = p;
      try {
        return smsLink('+919876543210', 'Hi Priya, ₹250 & thanks?');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    }

    const text = 'body=Hi%20Priya%2C%20%E2%82%B9250%20%26%20thanks%3F';
    for (final p in TargetPlatform.values) {
      final apple = p == TargetPlatform.iOS || p == TargetPlatform.macOS;
      expect(on(p), 'sms:+919876543210${apple ? '&' : '?'}$text', reason: p.name);
    }
  });
}
