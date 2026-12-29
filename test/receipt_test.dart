import 'dart:typed_data';
import 'dart:ui';

import 'package:expensetracker/receipt.dart';
import 'package:flutter_test/flutter_test.dart';

import 'receipts.dart';

const today = '2026-12-29';
Receipt read(List<ReceiptLine> lines) => readReceipt(lines, today: today);
Receipt typed(String text) => read(linesOf(text));

/// Everything that fills the form, for one-line comparisons.
(ReceiptStatus, bool, String, int?, bool, String?, String) all(Receipt r) => (r.status, r.incoming, r.party, r.paise, r.sure, r.date, r.reference);

/// The same screen, but without the count of shapes drawn.
List<ReceiptLine> uncounted(List<ReceiptLine> lines) => [
  for (final l in lines) ReceiptLine(l.text, left: l.left, top: l.top, right: l.right, bottom: l.bottom),
];

/// A screen whose amount reads [text], with [shapes] drawn there.
Receipt amount(String text, [int? shapes]) => read([
  const ReceiptLine('Paid to', left: 0, top: 0, right: 90, bottom: 20),
  const ReceiptLine('Corner Cafe', left: 0, top: 40, right: 90, bottom: 60),
  ReceiptLine(text, left: 200, top: 100, right: 300, bottom: 160, shapes: shapes),
]);

void main() {
  const paid = ReceiptStatus.paid;

  test('reads the real receipt layouts', () {
    expect(all(read(phonePe)), (paid, false, 'Kiran', 50000, true, '2026-10-13', '100000000001'));
    expect(all(read(upiAppPaid)), (paid, false, 'Corner Studio', 100000, true, '2026-12-28', ''));
    expect(all(read(paytmPaid)), (paid, false, 'Meera Stores', 23600, true, '2026-09-30', ''));
    expect(all(read(paytmReceived)), (paid, true, 'Tara Rao', 50000, true, '2026-10-11', '100000000004'));
    expect(all(read(phonePeDropped)), (paid, false, 'Asha Telecom', 100000, true, '2026-09-23', '100000000006'));
    expect(all(read(upiAppDropped)), (paid, false, 'Asha Rao', 15400, true, '2026-12-17', '100000000007'));
  });

  test('setting up an automatic payment is not a payment', () {
    final r = read(paytmAutopaySetUp);
    expect((r.status, r.party, r.paise), (ReceiptStatus.setUp, '', 90948));
  });

  test('asks about the amount when the shapes were not counted', () {
    var r = read(uncounted(phonePe));
    expect((r.paise, r.otherPaise, r.sure), (50000, 750000, false));
    r = read(uncounted(upiAppPaid));
    expect((r.paise, r.otherPaise, r.sure), (100000, 7100000, false));
    r = read(uncounted(upiAppDropped));
    expect((r.paise, r.otherPaise, r.sure), (15400, null, false));
    // The words settle it without counting.
    r = read(uncounted(paytmReceived));
    expect((r.paise, r.sure), (50000, true));
  });

  test('keeps an amount that really starts with 7', () {
    expect((amount('750', 4).paise, amount('750', 4).sure), (75000, true));
    expect((amount('7750', 4).paise, amount('7750', 4).sure), (75000, true));
    expect((amount('750', 3).paise, amount('750', 3).sure), (5000, true));
    // A 7 before a comma cannot be the sign.
    expect((amount('7,500').paise, amount('7,500').sure), (750000, true));
    // Nothing is left when the 7 is taken away.
    expect((amount('7').paise, amount('7').otherPaise, amount('7').sure), (700, null, false));
    expect((amount('705').paise, amount('705').otherPaise, amount('705').sure), (70500, null, false));
  });

  test('a sign read as a letter or bracket leaves the digits certain', () {
    for (final t in ['₹500', 'R500', '{500', 'Rs. 500', 'Paid ₹ 500']) {
      expect((amount(t).paise, amount(t).sure), (50000, true), reason: t);
    }
    expect(amount('x5000').paise, null, reason: 'a hidden card number');
  });

  test('an unexpected count of shapes is not trusted', () {
    for (final shapes in [2, 3, 6]) {
      expect(amount('7500', shapes).sure, false, reason: '$shapes');
    }
    expect((amount('236', 3).paise, amount('236', 3).sure), (23600, false));
  });

  test('words and digits that disagree need checking', () {
    final r = read([
      const ReceiptLine('236', left: 0, top: 0, right: 90, bottom: 60, shapes: 4),
      const ReceiptLine('Rupees Two Hundred Thirty Nine Only', left: 0, top: 80, right: 90, bottom: 100),
    ]);
    expect((r.paise, r.otherPaise, r.sure), (23900, 23600, false));
  });

  test('reads amounts in words', () {
    expect(wordsToPaise('Two Hundred Thirty Six'), 23600);
    expect(wordsToPaise('One Hundred and Five'), 10500);
    expect(wordsToPaise('Nine Hundred Nine and Forty Eight Paise'), 90948);
    expect(wordsToPaise('Twelve Thousand Forty'), 1204000);
    expect(wordsToPaise('One Lakh Twenty-Three Thousand Four Hundred Fifty Six'), 12345600);
    expect(wordsToPaise('Two Crore Five Lakh'), 2050000000);
    expect(wordsToPaise('Flve Hundred'), null);
    expect(wordsToPaise(''), null);
  });

  test('reads typed or copied payment text', () {
    expect(all(typed('Paid to Fresh Mart\n₹600\n12 Dec 2026\nRef 482190')), (paid, false, 'Fresh Mart', 60000, true, '2026-12-12', '482190'));
    expect(all(typed('Received from Rahul\n₹200\n22 Dec 2026\nRef 610044')), (paid, true, 'Rahul', 20000, true, '2026-12-22', '610044'));
    expect(all(typed('You paid Rs 1,250.50 to Fresh Mart on 20 Dec 2026.')), (paid, false, 'Fresh Mart', 125050, true, '2026-12-20', ''));
    final r = typed('Paid to Corner Cafe\n7250\n20 Dec 2026\nRef 551203');
    expect((r.party, r.paise, r.otherPaise, r.sure), ('Corner Cafe', 25000, 725000, false));
  });

  test('reads the usual bank messages', () {
    expect(all(typed('Sent Rs.500.00\nFrom Example Bank A/C *0000\nTo FRESH MART\nOn 12/12/26\nRef 100000000011\nNot You? Call 18000000000')), (
      paid,
      false,
      'FRESH MART',
      50000,
      true,
      '2026-12-12',
      '100000000011',
    ));
    expect(all(typed('Acct XX000 debited for Rs 240.00 on 12-Dec-26; FRESH MART credited. UPI:100000000012. Avl Bal Rs 9,000.00')), (
      paid,
      false,
      'FRESH MART',
      24000,
      true,
      '2026-12-12',
      '100000000012',
    ));
    final r = typed('Dear UPI user A/C X0000 debited by 236.0 on date 12Dec26 trf to FRESH MART Refno 100000000013');
    expect((r.party, r.paise, r.sure, r.date, r.reference), ('FRESH MART', 23600, false, '2026-12-12', '100000000013'));
    expect(all(typed('Acct XX000 is credited with Rs 200.00 on 22-Dec-26 from Rahul Rao. UPI:100000000014')), (
      paid,
      true,
      'Rahul Rao',
      20000,
      true,
      '2026-12-22',
      '100000000014',
    ));
  });

  test('a balance or cashback is not the amount, and two amounts need checking', () {
    expect(typed('Avl Bal Rs 9,000\nPaid Rs 240 to Fresh Mart').paise, 24000);
    expect(typed('Cashback ₹20 won\nPaid ₹240 to Fresh Mart').paise, 24000);
    final r = typed('Bill ₹300\nPaid ₹240 to Fresh Mart');
    expect((r.paise, r.otherPaise, r.sure), (24000, 30000, false));
  });

  test('recognises payments that did not go through', () {
    ReceiptStatus status(String t) => typed('$t\nPaid to Fresh Mart\n₹850').status;
    for (final t in ['Payment failed', 'Transaction Failed', 'Payment declined', 'Transaction unsuccessful', 'Payment cancelled']) {
      expect(status(t), ReceiptStatus.failed, reason: t);
    }
    for (final t in ['Payment pending', 'Processing your payment', 'Payment in progress']) {
      expect(status(t), ReceiptStatus.pending, reason: t);
    }
    expect(status('Transaction Successful'), paid);
    expect(status('Notes: failed exam fee'), paid);
  });

  test('works out dates', () {
    String? date(String t) => typed(t).date;
    expect(date('5 Dec 2026'), '2026-12-05');
    expect(date('Dec 5, 2026'), '2026-12-05');
    expect(date('2026-12-05'), '2026-12-05');
    expect(date('05/12/2026'), '2026-12-05');
    expect(date('28 Dec, 10:30 pm'), '2026-12-28', reason: 'the hour is not a year');
    expect(date('30 Dec, 10:30 pm'), '2025-12-30', reason: 'the last one that has passed');
    expect(date('30 Dec 2026'), null, reason: 'in the future');
    expect(date('31 Feb 2026'), null);
    expect(date('12 Marine Drive'), null);
  });

  test('leaves blank what is not there', () {
    const nothing = (paid, false, '', null, false, null, '');
    for (final t in ['', '   ', 'https://example.com/pay/500', 'upi://pay?pa=a@b&am=500', 'Good morning', '😀']) {
      expect(all(typed(t)), nothing, reason: t);
    }
    expect(typed('Paid to\nasha@examplebank\n₹50').party, '');
    expect(typed('Tap to pay\n₹50').party, '');
    expect(typed('Paid ₹0 to Fresh Mart').paise, null);
    expect(typed('Paid ₹99999999999 to Fresh Mart').paise, null);
    expect(typed('Paid to ${'a' * 200}').party.length, 60);
  });

  group('counting shapes', () {
    // Bars of the given widths, 4 apart, drawn 20 high in a 200 x 40 picture.
    int? count(List<int> bars, {int left = 40, int? boxLeft, bool dark = true, int gap = 4}) {
      final pixels = Uint8List(200 * 40 * 4), paper = dark ? 20 : 250, ink = dark ? 240 : 10;
      pixels.fillRange(0, pixels.length, paper);
      var x = left;
      for (final w in bars) {
        for (var y = 10; y < 30; y++) {
          pixels.fillRange((y * 200 + x) * 4, (y * 200 + x + w) * 4, ink);
        }
        x += w + gap;
      }
      return countShapes(pixels, 200, 40, Rect.fromLTRB((boxLeft ?? left).toDouble(), 10, (x - gap).toDouble(), 30));
    }

    test('counts them on dark and light screens', () {
      expect(count([12, 12, 12, 12]), 4);
      expect(count([12, 12, 3, 12], dark: false), 4);
    });
    test('includes a sign just left of what was read, but not a word', () {
      expect(count([12, 12, 12, 12], boxLeft: 56), 4);
      expect(count([12, 12, 12, 12], boxLeft: 65, gap: 13), 3);
    });
    test('gives up on touching shapes, a blank box or a box off the picture', () {
      expect(count([12, 28, 12]), null);
      expect(count([]), null);
      expect(countShapes(Uint8List(16), 2, 2, const Rect.fromLTRB(50, 50, 60, 60)), null);
    });
  });
}
