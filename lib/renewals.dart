import 'package:flutter/foundation.dart';

import 'ledger.dart';
import 'look.dart';
import 'money.dart';

/// How many [days] before a subscription renews this phone tells about it, and
/// at how many [minutes] after midnight. No days is never.
typedef Remind = ({int days, int minutes});
const Remind noRemind = (days: 0, minutes: 9 * 60);
final remind = ValueNotifier(noRemind);

/// The notifications of the coming year, the soonest first. The phone keeps them
/// and shows each on its day, also when the app is not opened in between.
List<Map<String, Object>> renewalReminders(Iterable<Subscription> all, Remind remind, {required bool hide}) {
  final list = <Map<String, Object>>[];
  if (remind.days == 0) return list;
  for (final s in all) {
    var next = s.next;
    for (var i = 0; i < 12; i++) {
      final d = DateTime.parse(next), text = '${rupees(s.paise)} will be added to your spending on ${d.day} ${monthNames[d.month - 1]}.';
      list.add({
        'id': s.id,
        'at': DateTime(d.year, d.month, d.day - remind.days, 0, remind.minutes).millisecondsSinceEpoch,
        'title': '${s.name} renews ${remind.days == 1 ? 'tomorrow' : 'in ${remind.days} days'}',
        'text': hide ? withoutAmounts(text) : text,
      });
      next = nextMonthly(next, s.day);
    }
  }
  return list..sort((a, b) => (a['at']! as int).compareTo(b['at']! as int));
}
