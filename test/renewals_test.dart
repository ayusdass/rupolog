import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/renewals.dart';
import 'package:flutter_test/flutter_test.dart';

const rent = Subscription(id: 'rent', name: 'Rent', paise: 500000, next: '2026-12-31', day: 31, category: 'Bills');
const music = Subscription(id: 'music', name: 'Music plan', paise: 11900, next: '2027-01-12', day: 12, category: 'Fun');

void main() {
  List<Map<String, Object>> list(int days, {int minutes = 540, bool hide = false}) =>
      renewalReminders(const [music, rent], (days: days, minutes: minutes), hide: hide);
  Object when(Map<String, Object> r) => DateTime.fromMillisecondsSinceEpoch(r['at']! as int);

  test('off means none', () => expect(list(0), isEmpty));

  test('each payment of the coming year, the soonest first', () {
    final all = list(3, minutes: 18 * 60 + 30);
    expect(all.length, 24);
    expect(all.first['title'], 'Rent renews in 3 days');
    expect(all.first['text'], '₹5,000 will be added to your spending on 31 December.');
    expect(all.take(4).map(when), [DateTime(2026, 12, 28, 18, 30), DateTime(2027, 1, 9, 18, 30), DateTime(2027, 1, 28, 18, 30), DateTime(2027, 2, 9, 18, 30)]);
    // February is short, so the 31st is its last day.
    expect(all.where((r) => r['id'] == 'rent').elementAt(2)['text'], contains('28 February'));
  });

  test('a day before says tomorrow, and hidden amounts stay hidden', () {
    final first = list(1, hide: true).first;
    expect(first['title'], 'Rent renews tomorrow');
    expect(first['text'], '₹•••• will be added to your spending on 31 December.');
  });
}
