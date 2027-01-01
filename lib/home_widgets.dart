import 'package:flutter/foundation.dart';

import 'ledger.dart';
import 'look.dart';
import 'money.dart';
import 'store.dart';

/// The choice in Account. App Lock does not hide them: it guards the records from
/// being changed.
final widgetsHidden = ValueNotifier(false);

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/// What the phone's Home Screen widgets show, ready as text. Anyone holding the
/// phone can read them, so with [hide] no amount leaves the app at all.
Map<String, Object> widgetFacts(AppData data, {required String today, required bool hide}) {
  final look = {'look': appearance.value.name};
  if (data.guest) return {...look, 'month': 'Rupolog', 'spent': 'Sign in first', 'left': '', 'part': -1, 'receive': '–', 'pay': '–'};
  final month = today.substring(0, 7), spent = spentIn(data.txs, month), budget = data.budget, sum = totals(data.txs);
  String said(String text) => hide ? withoutAmounts(text) : text;
  return {
    ...look,
    // Says which month, as it stays until the app is opened again.
    'month': '${_months[int.parse(month.substring(5)) - 1]} spending',
    'spent': said(rupees(spent)),
    'left': budget == 0
        ? ''
        : spent > budget
        ? said('${rupees(spent - budget)} over your budget')
        : said('${rupees(budget - spent)} remaining'),
    // Of 10000, for the bar. None when it would give the amount away.
    'part': budget == 0 || hide ? -1 : (spent * 10000 ~/ budget).clamp(0, 10000),
    'receive': said(signed(sum.receive)),
    'pay': said(signed(sum.pay)),
  };
}
