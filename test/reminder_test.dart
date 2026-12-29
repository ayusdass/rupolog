import 'package:expensetracker/reminder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const today = '2026-12-29', upi = 'aarav@examplebank';
  const plainText = 'Hi Rahul, ₹600 is still due from the amount I lent you on 5 Dec. Could you please send it back when you can? Thanks!';

  test('one loan reads exactly like the brief', () {
    expect(reminder(name: 'Rahul', paise: 60000, date: '2026-12-05', today: today), plainText);
    expect(reminder(name: 'Rahul', paise: 60000, date: '2025-12-05', today: today), contains('on 5 Dec 2025.'));
  });

  test('several loans together never invent one date', () {
    expect(
      reminder(name: 'Kabir', paise: 90000, today: today),
      'Hi Kabir, ₹900 is still due in total from the amounts I lent you. Could you please send it back when you can? Thanks!',
    );
  });

  test('the UPI ID sits before Thanks and can be switched without losing edits', () {
    final withId = reminder(name: 'Rahul', paise: 60000, date: '2026-12-05', today: today, upi: upi);
    expect(withId, plainText.replaceFirst(' Thanks!', ' You can pay me on UPI at $upi. Thanks!'));
    expect(toggleUpi(withId, upi), plainText);
    expect(toggleUpi(plainText, upi), withId);
    final edited = withId.replaceFirst('Hi', 'Hello');
    expect(toggleUpi(toggleUpi(edited, upi), upi), edited);
    expect(toggleUpi('Pay me soon', upi), 'Pay me soon You can pay me on UPI at $upi.');
    expect(toggleUpi('Send to $upi today', upi), isNot(contains(upi)));
    // The user's own wording about the ID goes as a whole sentence.
    const dotted = 'a.b@ok';
    expect(toggleUpi('Hi. Please pay me on UPI at $dotted. Thanks!', dotted), 'Hi. Thanks!');
    expect(toggleUpi('Hi!\nMy UPI is $dotted\nThanks!', dotted), 'Hi!\nThanks!');
  });

  test('UPI IDs look like name@bank', () {
    for (final ok in [upi, 'a.b-c_9@okaxis', '9855501001@ybl']) {
      expect(validUpi(ok), isTrue, reason: ok);
    }
    for (final bad in ['', 'aarav', '@bank', 'a@bank', 'a b@bank', 'aarav@', 'aarav@bank.com', 'aarav@@bank']) {
      expect(validUpi(bad), isFalse, reason: bad);
    }
  });

  test('phone numbers become international, Indian when no country is given', () {
    for (final s in ['98555 01001', '098555 01001', '+91 98555-01001', '919855501001', '0091 9855501001', '+91 098555 01001', '(98555) 01001']) {
      expect(internationalNumber(s), '+919855501001', reason: s);
    }
    expect(internationalNumber('+44 20 7946 0958'), '+442079460958');
    expect(internationalNumber('+44 (0)20 7946 0958'), '+442079460958');
    for (final bad in ['+91 98555 0100', '+91 98555 010011', '447911123456', '', '123', '98555', '+12', 'none', '9855501001234567']) {
      expect(internationalNumber(bad), isNull, reason: bad);
    }
  });
}
